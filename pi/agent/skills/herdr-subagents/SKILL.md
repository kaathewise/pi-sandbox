---
name: herdr-subagents
description: "Launch, track, and communicate with Pi subagents using herdr-core (hc). Use this skill when managing subagents for parallel tasks."
---

# Herdr Subagents (`hc`)

This skill describes how to launch, monitor, communicate with, and clean up Pi subagents using `herdr-core` (`hc`).

## 1. Launch a subagent

Start a background `pi` subagent with a unique name (1–32 chars of `a-z`, `0-9`, `-`, `_`). When run inside an `hc` terminal (`$HC_TERMINAL_ID` is set), the new terminal is automatically registered as a child of your terminal:

```bash
hc run --bg --cwd "$PWD" --name <unique-agent-name> -- pi
```

Wait for Pi to finish starting up and report `idle` before sending its first prompt:
```bash
hc wait <unique-agent-name> --timeout 30
```

When launching multiple subagents in parallel, start all of them with `hc run --bg ... -- pi` first, then wait once for all of them to finish booting:
```bash
hc wait --children all --timeout 30
```

### Forking parent context (optional)

By default, start a fresh subagent for self-contained tasks or unbiased reviews. If the subagent needs the parent's prior conversation history (e.g., parallel exploration from deep investigation context), call the `fork_session` tool first to create a clean forked session file ending at the last completed turn (excluding the current user prompt and in-flight tool calls), then launch the subagent with `--session`:

```bash
hc run --bg --cwd "$PWD" --name <unique-agent-name> -- pi --session "<forked-session-file>"
hc wait <unique-agent-name> --timeout 30
```

This opens the newly forked session without modifying the parent's session. Note that the forked subagent inherits the full prior context size (increasing input token cost).

## 2. Send messages to a subagent

Submit tasks or follow-up instructions using `hc send` (pastes text and presses Enter).

For a single subagent, pass `--wait` to wait for the turn it starts (timeout is in seconds, default `180`):
```bash
hc send <unique-agent-name> "Your task description here." --wait --timeout 180
```

For parallel subagents, send to each without `--wait`, then wait for all (or the first) to finish:
```bash
hc send <agent-1> "First task."
hc send <agent-2> "Second task."
hc wait --children all --timeout 180   # wait until no child is working
# or:
hc wait --children any --timeout 180   # return on the first child update (done, blocked, error, or message)
```

- Use `--if idle` with `hc send` to send only when the subagent is idle.
- `hc send` refuses to type into a `blocked` terminal unless `--force` is passed.
- If a subagent is blocked on a UI dialog or prompt, send named keys (`enter`, `esc`, `tab`, `up`, `down`, `ctrl+c`, etc.):
  ```bash
  hc keys <unique-agent-name> enter
  ```

## 3. Track subagent state & read output

Always inspect the returned state after `hc wait`—it returns on `done`, `blocked`, `error`, or exit, not only on success. Do not poll with `sleep`.

List live terminals (and their states):
```bash
hc ls
```

Inspect a specific subagent's detailed state (`working`, `idle`, `done`, `blocked`, `error`):
```bash
hc get <unique-agent-name>
```

Read a subagent's current screen and scrollback output:
```bash
hc read <unique-agent-name> --lines 120
```

## 4. Receive results from subagents

Subagents communicate back to the parent primarily through their terminal output, which the parent reads with `hc read`.

For complex or large responses, instruct the subagent in its prompt to write the final response to a Markdown file in a temporary directory and reply *only* with the file path. The parent agent can then read that file directly from the filesystem.

## 5. Clean up a subagent

When a subagent is finished, stop its process and remove the terminal:
```bash
hc kill <unique-agent-name>
hc rm <unique-agent-name>
```

*(Child terminals also end automatically when the parent terminal ends, unless launched with `--outlive-parent`.)*
