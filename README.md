# pi-sandbox

Opinionated pi sandbox tweaked to my personal preferences.

The main goal is to have a minimal Pi setup that runs in sandboxes, while allowing to spawn subagents monitored via Herdr (`herdr-app` + `herdr-core`). It is essential to keep it as lean as possible.

## What's included

- **Base image:** `docker.io/sbx/pi:latest` (Debian 13 DHI, Node 24, Pi, git, gh, ripgrep, fd, jq, nested Docker daemon), configured with `bash` as the default shell (`SHELL=/bin/bash`) and OSC 52 clipboard support (`PI_CLIPBOARD_OSC52=1`)
- **Pi-Bolt runtime (default):** Installs [Pi-Bolt](https://github.com/opensec-git/Pi-Bolt) into `~/.pi-bolt` (`PIBOLT_NO_AUTO_UPDATE=1`) and symlinks `~/.local/bin/pi` → `pi-bolt` (switch back to upstream Node Pi with `--kit-arg piBolt=false` or `pi-sbx --no-pi-bolt`). Both Pi 1.12+ and Pi-Bolt natively emit OSC 7501 status and OSC 7577 resume records for `herdr-core`, so no Herdr extension or wrapper is needed
- **Pi packages:** `npm:pi-web-search` (`web_search`, `url_context`), `git:github.com/sshkeda/pi-read` (native PDF/audio/video `read`), `npm:pi-lean-btw` (`/btw` side questions reusing prompt cache), and `npm:pi-compact-tools` (compact tool rows, preconfigured to `claude` style via `pi/agent/compact-tools.json`)
- **Pi extensions:** `pi/agent/extensions/fork-session.ts` (`fork_session` tool to cleanly fork the current session at the last completed turn for subagents)
- **Herdr (`herdr-core`):** Static Linux `herdr-core` (`hc`) binary (started via `sbx exec` by `bin/pi-sbx` so it inherits the full sandbox runtime environment), `config/herdr-core.toml`, and `pi/agent/skills/herdr-subagents/SKILL.md` (subagent orchestration via `hc`)
- **Custom instructions:** `pi/agent/AGENTS.md` baked directly to `/home/agent/.pi/agent/AGENTS.md` (omits `com.docker.sandbox/agent-context` so `sandboxd` does not prepend its default preamble)
- **Auth & network:** Proxy-managed Google Gemini (`GEMINI_API_KEY` via `sbx secret`), keeping real API keys on the host
- **Launcher:** `bin/pi-sbx` to start, stop, reconnect, and remove sandboxes from any project directory

## Prerequisites (one-time)

1. **Docker Buildx OCI exporter** (needed for local v3 source kits):
   ```bash
   docker buildx create --name sbx-builder --driver docker-container --use
   ```
   *(Or enable **Use containerd for pulling and storing images** in Docker Desktop Settings → General.)*

2. **Install Herdr / `herdr-core` (`hc`) on the host:**
   ```bash
   # Desktop app (includes herdr-core / hc)
   brew install --cask herdr-app
   # Or standalone herdr-core only:
   # curl -fsSL https://releases.herdr.dev/core/install.sh | sh
   ```

3. **Store your Gemini API key in `sbx`'s host proxy:**
   ```bash
   sbx secret set google
   ```

4. **Put `pi-sbx` on your `PATH`:**
   ```bash
   mkdir -p ~/.local/bin
   ln -sf "$(pwd)/bin/pi-sbx" ~/.local/bin/pi-sbx
   ```

## Usage

From any project directory:

```bash
# Create/start sandbox, register in host herdr-core, launch pi, and attach directly (Ctrl-\ to detach)
pi-sbx

# Start without attaching to the Pi terminal
pi-sbx -d

# Stop cleanly (parks kept terminals via hc server stop and unregisters from host herdr-core)
pi-sbx stop

# Restart later (herdr-core restores your kept terminal and resumes pi via OSC 7577)
pi-sbx

# Tear down (unregisters from host herdr-core and force-removes the sandbox)
pi-sbx rm
```

Options work after any subcommand:

```bash
pi-sbx -n my-proj -m google/gemini-4-neon -t high -- --continue
pi-sbx --no-pi-bolt -n my-proj-node
pi-sbx stop -n my-proj
pi-sbx rm -n my-proj
```

Environment defaults: `PI_SBX_MODEL` (`google/gemini-4-neon`), `PI_SBX_THINKING` (`high`), `PI_SBX_PI_BOLT` (`true`/`false`, unset uses kit default `true`), `PI_SBX_ATTACH` (`true`/`false`, default `true`).

Validate the kit after making changes:

```bash
sbx kit validate /path/to/pi-sandbox
```

## Extending the kit

- **Edit global agent instructions:** Modify `pi/agent/AGENTS.md`. Recreate sandboxes (`pi-sbx rm && pi-sbx`) to bake changes in, or push immediately to a running sandbox with `sbx cp pi/agent/AGENTS.md <name>:/home/agent/.pi/agent/AGENTS.md` and run `/reload` in Pi.
- **Add Pi packages:** Add `RUN pi install ...` lines to `pi-sandbox.dockerfile` (the `settings.json` lifecycle hook merges via `jq` so baked packages are preserved).
- **Add local extensions, skills, prompts, themes, or other Pi config:** Drop files under `pi/agent/` (e.g. `pi/agent/extensions/`, `pi/agent/skills/<skill-name>/SKILL.md`, `pi/agent/compact-tools.json`)—the whole directory is copied into `/home/agent/.pi/agent/`.
- **Add OS packages or tools:** Install as `USER root` in `pi-sandbox.dockerfile` (before `USER agent`).
- **Switch between Pi-Bolt and upstream Pi:** Pi-Bolt is enabled by default; pass `--no-pi-bolt` to `pi-sbx`, `--kit-arg piBolt=false` to `sbx run`, or `--build-arg USE_PI_BOLT=false` to `docker build` to use upstream Node Pi (optional `--kit-arg piBoltVariant=jit|x64-baseline|...` when using Pi-Bolt).
- **Update Pi, Pi-Bolt, or `herdr-core` version:** Bump `args.piVersion.default` / `args.piBoltVersion.default` / `args.herdrCoreVersion.default` in `pi-sandbox.yaml` (and matching `ARG` defaults in `pi-sandbox.dockerfile`), or pass `--kit-arg piVersion=X.Y.Z` / `--kit-arg piBoltVersion=X.Y.Z` / `--kit-arg herdrCoreVersion=X.Y.Z`.
- **Add another LLM provider or allowed domain:** Add hostnames to `capabilities` → `com.docker.sandbox/network-policy@1` and add a matching `com.docker.sandbox/credential@1` block in `pi-sandbox.yaml`, then store the secret with `sbx secret set <service>`.
- **Tweak `herdr-core` settings:** Edit `config/herdr-core.toml`.

## Layout

```text
.
├── pi-sandbox.yaml                           # sbx v3 workload descriptor
├── pi-sandbox.dockerfile                     # image overlay on docker.io/sbx/pi:latest
├── pi/agent/                                 # copied into ~/.pi/agent/
│   ├── AGENTS.md                             # baked ~/.pi/agent/AGENTS.md
│   ├── compact-tools.json                    # pi-compact-tools config (claude style)
│   ├── extensions/fork-session.ts            # fork_session tool for subagents
│   └── skills/herdr-subagents/SKILL.md       # baked ~/.pi/agent/skills/herdr-subagents/SKILL.md
├── config/herdr-core.toml                    # baked ~/.config/herdr-core/config.toml
└── bin/pi-sbx                                # host launcher (start / stop / rm)
```
