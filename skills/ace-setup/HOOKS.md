# Check hooks

Wire `ace/check.sh` into each agent's end-of-turn hook, so the checks in the verify files run every time an agent finishes a turn with changes, whether or not the agent remembers them. A failure keeps the agent working with the failing output as its next prompt.

1. Copy [templates/check.sh](templates/check.sh) to `ace/check.sh` and make it executable. It holds no project facts, so replace an older copy whole.
2. For each picked agent, merge its entry below into its file. Keep every other key, add the Ace entry to an existing event list, and replace an older entry whose command runs `ace/check.sh`. Default pick: Claude Code, Codex, Cursor, and Antigravity.

| Agent | File | Notes |
| --- | --- | --- |
| Claude Code | `.claude/settings.json` | VS Code also runs it when `chat.useClaudeHooks` is on. |
| Codex | `.codex/hooks.json` | Each person trusts it once with `/hooks`. Until then Codex skips it, also in unattended runs. |
| Cursor | `.cursor/hooks.json` | Runs from the project root. Cursor may skip the Claude Code entry, so it gets its own. |
| Antigravity | `.agents/hooks.json` | No trust step is documented. A hook that crashes or times out lets the agent finish. |

Claude Code:

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$CLAUDE_PROJECT_DIR/ace/check.sh\" --hook claude",
            "timeout": 900
          }
        ]
      }
    ]
  }
}
```

Codex:

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$(git rev-parse --show-toplevel)/ace/check.sh\" --hook codex",
            "timeout": 900
          }
        ]
      }
    ]
  }
}
```

Cursor:

```json
{
  "version": 1,
  "hooks": {
    "stop": [
      {
        "command": "bash ace/check.sh --hook cursor",
        "timeout": 900
      }
    ]
  }
}
```

Antigravity:

```json
{
  "ace-checks": {
    "Stop": [
      {
        "type": "command",
        "command": "bash \"$(git rev-parse --show-toplevel)/ace/check.sh\" --hook antigravity",
        "timeout": 900
      }
    ]
  }
}
```

An agent without a hook (OpenCode, or one not picked) runs `bash ace/check.sh` itself, as the `## Ace` block in the root agents file says.
