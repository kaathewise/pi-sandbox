# Sandbox Agent Instructions

You are running inside an isolated Docker Sandbox (`sbx`) microVM.

## Persistent Environment (`/etc/sandbox-persistent.sh`)

`/etc/sandbox-persistent.sh` is sourced automatically in every shell context (`BASH_ENV`, login, and interactive). Append `export VAR=value` or core tool initializers (e.g. `nvm.sh`, `sdkman-init.sh`) here to persist across bash calls.

- **NEVER add shell completions** (`bash_completion` for NVM, SDKMAN, etc.) to `/etc/sandbox-persistent.sh`: it runs before every bash command (outside tab-completion contexts) and causes silent total bash failure. Fix by removing the completion line and restarting the session.
- **Missing newly installed tools in `PATH`:** run commands in a fresh login shell (`bash -l -c "<command>"`) so updated persistent env is loaded instead of a stale snapshot.

## Sandbox Name

Always read this sandbox's name from `$SANDBOX_NAME` (or `$SANDBOX_VM_ID` in older sandboxes) and substitute it into every `sbx` command you give the user. Never leave `<sandbox-name>` placeholders or guess from the directory/branch.

## Network Policy & Troubleshooting

Outbound traffic is restricted by a firewall; blocked HTTP/HTTPS requests return **HTTP 403** with an actionable body:

- **`Approval required for <host>`** — Do **not** suggest `sbx policy allow`. Give the user the sandbox name and host to approve:
  ```bash
  sbx policy approval ls
  sbx policy approval inspect <approval-id>
  sbx policy approval respond <approval-id> --option <option-id>
  ```
- **`Blocked by local rule for <host>`** — Local deny rules override allow rules. Have the user inspect and remove the deny:
  ```bash
  sbx policy ls <sandbox-name> --wide
  sbx policy rm network --sandbox <sandbox-name> --resource <host>  # or omit --sandbox for global
  ```
- **`Blocked by org policy`** — Centralized org policy; do **not** suggest `sbx policy allow`. Tell the user to contact IT.
- **Default deny (`Blocked by network policy: domain <host>` / `no matching allow rule`)** — Ask the user to allow it (prefer `--sandbox` scope):
  ```bash
  sbx policy allow network --sandbox <sandbox-name> <domain>[,<domain>…]  # or "**" for all non-denied
  ```

Inspect rules/blocks with `sbx policy log <sandbox-name>` and `sbx policy ls <sandbox-name>`.

**Connection errors or slow timeouts (non-403):** The proxy may have misdetected the host IP stack (or dual-stack happy-eyeballs is waiting on a broken IPv6/IPv4 route). Ask the user to set `DOCKER_SANDBOXES_IP_STACK` to `ipv4only`, `ipv6only`, or `dual-stack` before starting `sandboxd`.

## Ports, Host Services & Docker Networking

- **Publish a sandbox port to the host:** Services must bind to `0.0.0.0` or `::` (not `127.0.0.1`). Ask the user to run:
  ```bash
  sbx port publish <sandbox-name> [[HOST_IP:]HOST_PORT:]SANDBOX_PORT[/PROTOCOL]
  # Also: sbx port ls <sandbox-name> | sbx port unpublish <sandbox-name> <spec>
  ```
  Default protocol is `tcp4` (IPv4-only, matching `0.0.0.0`). Only use `tcp`/`tcp6` (or `udp`/`udp6`) if the service listens on `::`—dual-stack `tcp` resets IPv6 connections forwarded to an IPv4-only listener.
- **Reach host services:** Use `http://host.docker.internal:<port>` for host `localhost` services (requires `localhost:<port>` in the network allowlist). Other host LAN IPs are reachable directly if allowed.
- **Nested Docker:** `localhost` is in `no_proxy` (published container ports work). For direct container-network access, add that network to `no_proxy`.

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
