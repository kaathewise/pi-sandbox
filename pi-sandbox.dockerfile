FROM docker.io/sbx/pi:latest

ARG TARGETARCH
ARG PI_VERSION=1.12.0
ARG HERDR_VERSION=0.9.5

# Ensure requested Pi version and install herdr static Linux binary as root
USER root
RUN set -eux; \
    if [ "$(pi --version 2>/dev/null || true)" != "${PI_VERSION}" ]; then \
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
    mkdir -p /home/agent/.config/herdr; \
    chown -R agent:agent /home/agent/.config/herdr

USER agent

RUN mkdir -p /home/agent/.pi/agent/extensions
RUN herdr integration install pi

RUN pi install npm:pi-web-search
RUN pi install git:github.com/sshkeda/pi-read

# 3. Bake herdr config, herdr-subagents skill, and custom AGENTS.md
COPY --chown=agent:agent config/herdr.toml /home/agent/.config/herdr/config.toml
COPY --chown=agent:agent skills /home/agent/.pi/agent/skills
COPY --chown=agent:agent AGENTS.md /home/agent/.pi/agent/AGENTS.md

ENTRYPOINT ["pi"]
