---
name: herdr-subagents
description: "Launch, track, and communicate with subagents using Herdr. Use this skill when managing subagents for parallel tasks."
---

# Herdr Subagents

This skill describes how to launch, monitor, and communicate with subagents using Herdr.

## 1. Launch a subagent

Always create a new **workspace** for the subagent (do not split the current pane and do not add tabs to the current workspace):

```bash
herdr workspace create --cwd "$PWD" --label <unique-agent-name> --no-focus
```

Extract `.result.root_pane.pane_id` (and `.result.workspace.workspace_id` for cleanup later) from the JSON response, then start a `pi` subagent in that pane (always use `--kind pi`):
```bash
herdr agent start <unique-agent-name> --kind pi --pane <returned-pane-id>
```
*Note: `herdr agent start` waits for interactive readiness (default `--timeout 30000`). If the returned status is not yet `idle`, run `herdr agent wait <unique-agent-name> --until idle` before interacting with it.*

### Forking parent context (optional)

By default, start a fresh subagent for self-contained tasks or unbiased reviews. If the subagent needs the parent's prior conversation history (e.g., parallel exploration from deep investigation context), call the `fork_session` tool first to create a clean forked session file ending at the last completed turn (excluding the current user prompt and in-flight tool calls), then launch the subagent with `--session`:

```bash
herdr agent start <unique-agent-name> --kind pi --pane <returned-pane-id> -- --session "<forked-session-file>"
```

This opens the newly forked session without modifying the parent's session. Note that the forked subagent inherits the full prior context size (increasing input token cost).

## 2. Track subagent's state

To list all active agents (their names, statuses, and `workspace_id`s):
```bash
herdr agent list
```

To monitor a specific subagent's lifecycle state (such as `idle`, `working`, `blocked`, or `done`), retrieve its status:
```bash
herdr agent get <unique-agent-name>
```

To block execution until the subagent reaches a specific state:
```bash
herdr agent wait <unique-agent-name> --until <desired-state> --timeout 120000
```

To inspect the subagent's terminal output to understand its progress (outputs plain text, not JSON):
```bash
herdr agent read <unique-agent-name> --source recent-unwrapped --lines 120
```

## 3. Send messages to subagent

Submit tasks or messages to the subagent using the `prompt` command. Using `--wait` automatically waits for a settled state (`idle`, `done`, or `blocked`) after submission:
```bash
herdr agent prompt <unique-agent-name> "Your task description here." --wait --timeout 120000
```

If the subagent is blocked on a UI or prompt, you can send logical keys:
```bash
herdr agent send-keys <unique-agent-name> enter
```

## 4. Send messages to parent

Subagents communicate back to the parent agent primarily through their terminal output, which the parent reads using `herdr agent read`. 

For complex or large responses, the parent should explicitly instruct the subagent in its prompt to write the final response to a Markdown file in a temporary directory and reply *only* with the file path. The parent agent can then read that file directly from the filesystem.

## 5. Clean up a subagent

There is no `herdr agent stop` command. When a subagent is finished, close its workspace using the `.result.workspace.workspace_id` returned by `herdr workspace create` (or from `herdr agent list`):
```bash
herdr workspace close <workspace-id>
```
