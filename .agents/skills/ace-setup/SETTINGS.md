# Settings module (`settings`)

Configures `ace/config.json`. Read [config.schema.json](config.schema.json) for all keys, defaults, and descriptions.

## Step 1 of 1 · ⚙️ Project settings

Ask in one step card (skip Q2 if no ticket tracker is configured, unless asked). Note that Ace works with sensible defaults without this file, and the user can reply `"save defaults"` or answer only what changes (e.g. `"1B, 3B+C"`). Use plain-English titles, not raw JSON keys.

- **Why:** Controls how much Ace fixes automatically, how reviews and PRs behave, and whether planning records decision notes.
- **Questions:**
  1. **Auto-fixes in reviews & PR cleanup**: **A)** Obvious fixes only (recommended — fixes clear bugs when asked, leaves judgment calls to you) · **B)** Report only, no auto-fixes · **C)** Also pick a fix when several are reasonable.
  2. _(If a ticket tracker is set up)_ **Automated ticket handling**: **A)** Keep a person in the loop (recommended — you mark tickets ready and review rejected ones) · **B)** Auto-ready approved plan tickets (note: automated workers will build them straight to a PR; audit tickets still wait) · **C)** Auto-ready plans and auto-close rejected tickets · **D)** Pick each separately.
  3. **Reviews & pull requests** _(combine any, or **A**)_: **A)** Keep defaults: same-model review allowed, non-draft PRs, 1,000-line cap (recommended — lowest friction) · **B)** Require a different AI model for reviews (catches mistakes the first model missed) · **C)** Open PRs as drafts · **D)** Custom PR line cap (`0` for off).
  4. **Architecture decision notes (ADRs)**: Save short notes in `ace/adrs/` explaining big, hard-to-reverse choices? **A)** Off (recommended — lighter repo until needed) · **B)** On.

## Save

Preview and confirm if changed from defaults; write directly on `"save defaults"` or all **A**s.

Resolve `<SCHEMA>`: `../.agents/skills/ace-setup/config.schema.json`, else `../.claude/skills/ace-setup/config.schema.json`, else `$id` in [config.schema.json](config.schema.json). Preserve any existing `ticket_tracker`; omit ticket-autonomy keys if Q2 was skipped. Write `ace/config.json` from [templates/config.json](templates/config.json) and close per [SKILL.md](SKILL.md).
