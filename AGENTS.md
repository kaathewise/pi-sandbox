# Sandbox Agent Instructions

You are running inside an isolated Docker Sandbox (`sbx`) microVM.

## Environment

- **User & Home:** Non-root user `agent` (`/home/agent`). Passwordless `sudo` is available.
- **Workspace:** The host project directory is mounted at its host path; edits apply directly to the mounted workspace.
- **Docker:** A dedicated, sandbox-local Docker daemon is available inside the microVM.
- **Packages:** Base tools include `bash`, `git`, `gh`, `node` (24), `npm`, `rg`, `fd`, `jq`, `curl`, `tmux`, and `herdr`. Install additional OS packages with `sudo apt-get update && sudo apt-get install -y <package>`.
- **Network & Auth:** Outbound traffic is restricted by the sandbox network policy. Provider API credentials are injected by the host proxy—do not run `/login` or `pi auth login` inside the sandbox, and do not print sentinel tokens.

## Pi & Preinstalled Extensions

- `pi` is preinstalled with `defaultProjectTrust: "always"` in `~/.pi/agent/settings.json`.
- **`pi-web-search`** (`web_search` and `url_context` tools) and **`pi-read`** (native PDF, audio, and video support for `read` on multimodal models like Gemini) are preinstalled as Pi packages.
- **`herdr`** is installed at `/usr/local/bin/herdr` (with its Pi state integration and the `herdr-subagents` skill under `~/.pi/agent/skills/herdr-subagents/SKILL.md`). Only use `herdr` subagent commands when `test "${HERDR_ENV:-}" = 1` passes.
