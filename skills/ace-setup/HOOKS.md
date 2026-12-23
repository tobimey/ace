# Check hooks

Wire `ace/check.sh` into each agent's end-of-turn hook so verify checks run automatically whenever an agent finishes a turn with changes, feeding failures back as the next prompt. A prompt hook (`--start`) remembers the tree, so a turn that changes nothing skips the checks; Antigravity has no such event.

Run [wire-hooks.sh](scripts/wire-hooks.sh) as `bash <dir>/wire-hooks.sh [--agents claude,codex,cursor,antigravity|none] [--dry-run]`. It installs a launcher for local `.agents/skills` (which tells the agent when they are missing) or copies [check.sh](templates/check.sh) elsewhere. Report `runner: review` without replacing custom scripts. Only picked Stop hooks change:

| Agent | File | Notes |
| --- | --- | --- |
| Claude Code (`claude`) | `.claude/settings.json` | VS Code also runs it when `chat.useClaudeHooks` is on. |
| Codex (`codex`) | `.codex/hooks.json` | Each person trusts it with `/hooks`, again after a hook changes. Until then Codex skips it, also in unattended runs. |
| Cursor (`cursor`) | `.cursor/hooks.json` | Runs from the project root with its own entry. |
| Antigravity (`antigravity`) | `.agents/hooks.json` | No trust step documented; a crash or timeout lets the agent finish. |

Default pick: `claude,codex,cursor,antigravity`. An agent without a hook (OpenCode, or one not picked) runs `bash ace/check.sh` itself, as the `## Ace` block in the root agents file says.
