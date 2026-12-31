FROM docker.io/sbx/pi:latest

ARG TARGETARCH
ARG PI_VERSION=1.12.0
ARG USE_PI_BOLT=true
ARG PI_BOLT_VERSION=1.7.4
ARG PI_BOLT_VARIANT=""
ARG HERDR_VERSION=0.9.5

# Ensure requested Pi version (when using upstream Node Pi) and install herdr static Linux binary as root
USER root
RUN set -eux; \
    if [ "${USE_PI_BOLT}" != "true" ] && [ "$(pi --version 2>/dev/null || true)" != "${PI_VERSION}" ]; then \
      npm install -g --ignore-scripts "@earendil-works/pi-coding-agent@${PI_VERSION}"; \
    fi; \
    case "${TARGETARCH}" in \
      amd64) HERDR_ARCH="x86_64" ;; \
      arm64) HERDR_ARCH="aarch64" ;; \
      *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/herdrdev/herdr/releases/download/v${HERDR_VERSION}/herdr-linux-${HERDR_ARCH}" \
      -o /usr/local/bin/herdr; \
    chmod 0755 /usr/local/bin/herdr; \
    usermod -s /bin/bash agent; \
    mkdir -p /home/agent/.config/herdr; \
    chown -R agent:agent /home/agent/.config/herdr

USER agent

ENV SHELL=/bin/bash \
    PIBOLT_NO_AUTO_UPDATE=1 \
    PI_CLIPBOARD_OSC52=1

RUN mkdir -p /home/agent/.pi/agent/extensions /home/agent/.local/bin

# Either install Pi-Bolt (built-in Herdr integration + ~/.local/bin/pi wrapper)
# or install Herdr's extension for upstream Node Pi.
RUN set -eux; \
    if [ "${USE_PI_BOLT}" = "true" ]; then \
      curl -fsSL https://pi-bolt.opensec.in/install.sh \
        | PIBOLT_YES=1 \
          PIBOLT_VERSION="pi-bolt-v${PI_BOLT_VERSION}" \
          PIBOLT_VARIANT="${PI_BOLT_VARIANT}" \
          PIBOLT_INSTALL=/home/agent/.pi-bolt \
          PIBOLT_BIN_DIR=/home/agent/.local/bin \
          PIBOLT_EXTENSIONS=no \
          PIBOLT_PASEO=no \
          sh; \
      printf '%s\n' \
        '#!/bin/sh' \
        'case "${1:-}" in' \
        '  install|remove|uninstall|update|list|config|auth|mcp|compile|doctor|-h|--help|-v|--version|--herdr-pi)' \
        '    exec /home/agent/.local/bin/pi-bolt "$@" ;;' \
        '  *)' \
        '    exec /home/agent/.local/bin/pi-bolt --herdr-pi "$@" ;;' \
        'esac' \
        > /home/agent/.local/bin/pi; \
      chmod 0755 /home/agent/.local/bin/pi; \
    else \
      herdr integration install pi; \
    fi

RUN pi install npm:pi-web-search
RUN pi install git:github.com/sshkeda/pi-read
RUN pi install npm:pi-lean-btw
RUN pi install npm:pi-compact-tools

# Bake herdr config and ~/.pi/agent files (AGENTS.md, skills/, extensions/, etc.)
COPY --chown=agent:agent config/herdr.toml /home/agent/.config/herdr/config.toml
COPY --chown=agent:agent pi/agent /home/agent/.pi/agent

ENTRYPOINT ["pi"]
