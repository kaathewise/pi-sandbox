FROM docker.io/sbx/pi:latest

ARG TARGETARCH
ARG PI_VERSION=1.12.0
ARG USE_PI_BOLT=true
ARG PI_BOLT_VERSION=1.7.4
ARG PI_BOLT_VARIANT=""
ARG HERDR_CORE_VERSION=0.1.23

# Ensure requested Pi version (when using upstream Node Pi) and install herdr-core static Linux binary as root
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
    curl -fsSL "https://releases.herdr.dev/core/${HERDR_CORE_VERSION}/herdr-core-linux-${HERDR_ARCH}.tar.gz" \
      | tar -xz -C /usr/local/bin herdr-core; \
    chmod 0755 /usr/local/bin/herdr-core; \
    ln -sf herdr-core /usr/local/bin/hc; \
    usermod -s /bin/bash agent; \
    mkdir -p /home/agent/.config/herdr-core; \
    chown -R agent:agent /home/agent/.config/herdr-core

USER agent

ENV SHELL=/bin/bash \
    PIBOLT_NO_AUTO_UPDATE=1 \
    PI_CLIPBOARD_OSC52=1

RUN mkdir -p /home/agent/.pi/agent/extensions /home/agent/.local/bin

# Install Pi-Bolt and symlink ~/.local/bin/pi -> pi-bolt (both Pi 1.12+ and
# Pi-Bolt natively emit OSC 7501 status and OSC 7577 resume for herdr-core).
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
      ln -sf /home/agent/.local/bin/pi-bolt /home/agent/.local/bin/pi; \
    fi

RUN pi install npm:pi-web-search
RUN pi install git:github.com/sshkeda/pi-read
RUN pi install npm:@lanlance/pi-btw
RUN pi install npm:pi-compact-tools

# Bake herdr-core config and ~/.pi/agent files (AGENTS.md, skills/, extensions/, etc.)
COPY --chown=agent:agent config/herdr-core.toml /home/agent/.config/herdr-core/config.toml
COPY --chown=agent:agent pi/agent /home/agent/.pi/agent

ENTRYPOINT ["pi"]
