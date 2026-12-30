---
name: herdr-subagents
description: "Launch, track, and communicate with subagents using Herdr. Use this skill when managing subagents for parallel tasks."
---

# Herdr Subagents

This skill describes how to launch, monitor, and communicate with subagents using Herdr. Before executing these commands, verify you are running inside a Herdr-managed pane by ensuring `test "${HERDR_ENV:-}" = 1` passes.

## 1. Launch a subagent

Always create a new **tab** in the current workspace for the subagent (do not split the current pane and do not create a new workspace):

```bash
herdr tab create --cwd "$PWD" --no-focus
```

Extract `.result.root_pane.pane_id` from the JSON response, then start the subagent in that pane:
```bash
herdr agent start <unique-agent-name> --kind <agent-kind> --pane <returned-pane-id>
```
*Note: Wait for the subagent to become `idle` before interacting with it.*

## 2. Track subagent's state

To monitor the subagent's lifecycle state (such as `idle`, `working`, `blocked`, or `done`), retrieve its status:
```bash
herdr agent get <unique-agent-name>
```

To block execution until the subagent reaches a specific state:
```bash
herdr agent wait <unique-agent-name> --until <desired-state> --timeout 120000
```

To inspect the subagent's terminal output to understand its progress:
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
