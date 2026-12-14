# Cycle module (`cycle`)

Configures background automation in `ace/CYCLE.md` and optional GitHub Actions workflows from [templates/RUNNER_RECIPES.md](templates/RUNNER_RECIPES.md). Ask for no tokens or secrets.

## Step 1 · 🔄 Automated runs

- **Why:** Runs Ace automatically in the background (e.g. reviewing every new PR in GitHub Actions or working ready tickets on a schedule) instead of you typing prompts in chat. Skip while you prefer starting runs yourself.
- **Question:** How should Ace runs start? **A)** I'll start runs in chat for now (recommended until you want background automation) · **B)** GitHub Actions (recommended for turnkey CI) · **C)** Cloud agent UI (Cursor Cloud, Codex Cloud, Claude Web, etc.) · **D)** Local CLI, cron, or another runner.
- **On A:** leave `ace/CYCLE.md` absent, note Ace will suggest next steps in chat, and close per [SKILL.md](SKILL.md).

## Step 2 · ⚡ Pick jobs & workflows

Read [templates/RUNNER_RECIPES.md](templates/RUNNER_RECIPES.md) for triggers, prompts, and workflow files. Ask in one step card (include Q3 only for GitHub Actions):

- **Why:** Picks which background jobs run automatically, when they trigger, and any special runner limits.
- **Jobs:** 🔍 **PR reviews** (once per PR) · 🛠️ **Ticket worker** (next ready ticket; needs tickets) · 🛡️ **Audits** (files up to 3 tickets/domain; needs tickets) · 🌱 **Garden** (one cleanup PR/run) · 🩺 **PR babysit** (fixes CI & comments; cloud agent or CLI only).
- **Questions:**
  1. **Jobs & triggers**: **A)** PR reviews on PR open/ready (recommended — lowest risk, needs no ticket tracker) · **B)** PR reviews + Ticket worker (every 4h) · **C)** Custom combination.
  2. **Runner quirks**: Does your runner differ from a local session (e.g. fixed prompt without PR numbers, restricted tokens/branches, or posting under your personal GitHub account)? **A)** No, runs normally (recommended for most setups) · **B)** Yes (describe what differs).
  3. _(GitHub Actions only)_ **Workflow files**: Write `.github/workflows/ace-*.yml` starters? **A)** Yes, create starter workflows (recommended — ready to edit and commit) · **B)** Write `ace/CYCLE.md` only.

Prerequisites before saving (grouped if multiple apply):

- **Ticket worker / Audits**: run `tickets` first if no tracker exists. Ticket worker uses concurrency 1; if `ready_approved_tickets` is unset in `ace/config.json`, ask the ticket-automation question from `settings`. Ask domains/topics for Audits or Garden.
- **On 2B**: record each quirk under `Runners` in `ace/CYCLE.md` (`Detect` via a runner-only env var/fact like `GITHUB_ACTIONS=true`, `Target`, `Limits`, and any overridden job), prefixing its prompts with `Runner: NAME.`.

## Save

Preview runner, jobs/triggers, overrides, and files (`ace/CYCLE.md`, any `.github/workflows/ace-*.yml`) and confirm before writing.

On confirm: write `ace/CYCLE.md` with sections `After Plan` / `After Build` / `After Review` / `After Audit` (handoff actions when a workflow ends, if needed), `Runs` (from [templates/RUNNER_RECIPES.md](templates/RUNNER_RECIPES.md)), and `Runners` (if needed). Scaffold confirmed GitHub Actions files (preserving existing ones), or print matching Cloud Agent / Local CLI rows from those recipes. Check git tracking of `.agents/skills/`, `.claude/skills/`, and `skills-lock.json`, and print a short pre-flight checklist:

- 📦 Ace skills committed to git (`✅ Tracked` or `⚠️ Commit: <paths>`)
- 🔑 Runner has `git`, `bash`, `jq`, logged-in `gh`, git identity, and model API key (plus tracker CLI if used)
- 🔓 Headless permissions allow `git`, `gh`, `bash`, and verify checks
- 🏷️ Optional: set `ACE_MODEL` for model attribution, and use a different model for reviews

Close per [SKILL.md](SKILL.md).
