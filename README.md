# pi-sandbox

Opinionated pi sandbox tweaked to my personal preferences.

The main goal is to have a minimal Pi setup that runs in sandboxes, while allowing to spawn subagents monitored via Herdr (`herdr-app` + `herdr-core`). It is essential to keep it as lean as possible.

## What's included

- **Base image:** `docker.io/sbx/pi:latest` (`linux/arm64` for Apple Silicon; Debian 13 DHI, Node 24, git, gh, ripgrep, fd, jq, nested Docker daemon), configured with `bash` as the default shell (`SHELL=/bin/bash`) and OSC 52 clipboard support (`PI_CLIPBOARD_OSC52=1`)
- **Pi-Bolt runtime:** Installs [Pi-Bolt](https://github.com/opensec-git/Pi-Bolt) into `~/.pi-bolt` (`PIBOLT_NO_AUTO_UPDATE=1`) and symlinks `~/.local/bin/pi` → `pi-bolt`. Pi-Bolt natively emits OSC 7501 status and OSC 7577 resume records for `herdr-core`, so no Herdr extension or wrapper is needed
- **Pi packages:** `npm:pi-web-search` (`web_search`, `url_context`), `git:github.com/sshkeda/pi-read` (native PDF/audio/video `read`), `npm:@lanlance/pi-btw` (`/btw` side questions reusing prompt cache), and `npm:pi-compact-tools` (compact tool rows, preconfigured to `claude` style via `pi/agent/compact-tools.json`)
- **Pi extensions:** `pi/agent/extensions/fork-session.ts` (`fork_session` tool to cleanly fork the current session at the last completed turn for subagents)
- **Herdr (`herdr-core`):** Static Linux arm64 `herdr-core` (`hc`) binary (started via `sbx exec` by `bin/pi-sbx` so it inherits the full sandbox runtime environment), `config/herdr-core.toml`, and `pi/agent/skills/herdr-subagents/SKILL.md` (subagent orchestration via `hc`)
- **Custom instructions:** `pi/agent/AGENTS.md` baked directly to `/home/agent/.pi/agent/AGENTS.md` (omits `com.docker.sandbox/agent-context` so `sandboxd` does not prepend its default preamble)
- **Auth & network:** Proxy-managed Google Gemini (`GEMINI_API_KEY` via `sbx secret`), keeping real API keys on the host
- **Prebuilt GHCR image & CI:** `.github/workflows/build-kit.yml` builds and publishes `ghcr.io/kaathewise/pi-sandbox:latest` natively on `ubuntu-24.04-arm` whenever kit files change on `main`
- **Launcher:** `bin/pi-sbx` to start, stop, reconnect, and remove sandboxes from any project directory (uses the prebuilt GHCR image by default; `--local` builds from the local checkout)

## Prerequisites (one-time)

1. **Allow GHCR kit pulls in `sbx`:**
   ```bash
   sbx settings set kit.allowedSources '["docker.io/","ghcr.io/kaathewise/"]'
   ```
   *(If the GHCR package is private, also authenticate via `sbx secret set --registry ghcr.io` or `docker login ghcr.io`. To make it public, change package visibility in GitHub → Packages → `pi-sandbox` → Package settings.)*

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

*(Optional, only needed for local source builds with `pi-sbx --local` if you prefer host Docker Buildx over `sbx-kit-builder`: `docker buildx create --name sbx-builder --driver docker-container --use` or enable **Use containerd for pulling and storing images** in Docker Desktop Settings → General.)*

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
pi-sbx --local -n my-proj-dev
pi-sbx -k ghcr.io/kaathewise/pi-sandbox:sha-1234567
pi-sbx stop -n my-proj
pi-sbx rm -n my-proj
```

Environment defaults: `PI_SBX_KIT` (`ghcr.io/kaathewise/pi-sandbox:latest`), `PI_SBX_MODEL` (`google/gemini-4-neon`), `PI_SBX_THINKING` (`high`), `PI_SBX_ATTACH` (`true`/`false`, default `true`).

Validate the kit after making changes:

```bash
sbx kit validate /path/to/pi-sandbox
```

## Extending the kit

- **Edit global agent instructions:** Modify `pi/agent/AGENTS.md`. Push to `main` (GitHub Actions rebuilds and publishes `ghcr.io/kaathewise/pi-sandbox:latest`) or test locally with `pi-sbx rm && pi-sbx --local`, or push immediately to a running sandbox with `sbx cp pi/agent/AGENTS.md <name>:/home/agent/.pi/agent/AGENTS.md` and run `/reload` in Pi.
- **Add Pi packages:** Add `RUN pi install ...` lines to `pi-sandbox.dockerfile` (the `settings.json` lifecycle hook merges via `jq` so baked packages are preserved).
- **Add local extensions, skills, prompts, themes, or other Pi config:** Drop files under `pi/agent/` (e.g. `pi/agent/extensions/`, `pi/agent/skills/<skill-name>/SKILL.md`, `pi/agent/compact-tools.json`)—the whole directory is copied into `/home/agent/.pi/agent/`.
- **Add OS packages or tools:** Install as `USER root` in `pi-sandbox.dockerfile` (before `USER agent`).
- **Update Pi-Bolt or `herdr-core` version:** Bump `args.piBoltVersion.default` / `args.herdrCoreVersion.default` in `pi-sandbox.yaml` (and matching `ARG` defaults in `pi-sandbox.dockerfile`). Optional arm64 variant override: `--kit-arg piBoltVariant=jit|arm64|arm64-jit` when building locally.
- **Add another LLM provider or allowed domain:** Add hostnames to `capabilities` → `com.docker.sandbox/network-policy@1` and add a matching `com.docker.sandbox/credential@1` block in `pi-sandbox.yaml`, then store the secret with `sbx secret set <service>`.
- **Tweak `herdr-core` settings:** Edit `config/herdr-core.toml`.

## Layout

```text
.
├── .github/workflows/build-kit.yml           # native arm64 CI build & push to GHCR
├── pi-sandbox.yaml                           # sbx v3 workload descriptor
├── pi-sandbox.dockerfile                     # arm64 image overlay on docker.io/sbx/pi:latest
├── pi/agent/                                 # copied into ~/.pi/agent/
│   ├── AGENTS.md                             # baked ~/.pi/agent/AGENTS.md
│   ├── compact-tools.json                    # pi-compact-tools config (claude style)
│   ├── extensions/fork-session.ts            # fork_session tool for subagents
│   └── skills/herdr-subagents/SKILL.md       # baked ~/.pi/agent/skills/herdr-subagents/SKILL.md
├── config/herdr-core.toml                    # baked ~/.config/herdr-core/config.toml
└── bin/pi-sbx                                # host launcher (start / stop / rm)
```
