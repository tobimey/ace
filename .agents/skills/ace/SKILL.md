---
name: ace
description: "Use when the user asks about Ace itself ('help', 'what can Ace do', 'how do I configure X', 'what's set up here') or asks where current work stands ('what's next', 'continue', 'where are we', or names a ticket or pull request with no ask). Skip for general coding edits or tasks handled by another Ace skill."
---

# Ace

Answer questions about Ace, or check where current work stands and recommend the next `/ace-*` skill. Stay read-only until the user confirms an action. Follow Conventions below.

## Help

For `"help"`, `"what can Ace do"`, `"how do I configure X"`, or `"what's set up here"`:

1. Read `ace/` (for what is set up), `../ace-setup/config.schema.json` (for settings), and any `../ace-*/SKILL.md` the question needs.
2. Answer plainly and change nothing. For bare `"help"`, list what is set up, the main workflows with one example prompt each, and one concrete next step.
3. For deeper docs, link `docs/SKILLS.md` or `docs/CONFIGURATION.md` at `https://github.com/tobimey/ace/blob/main/` (noting they may describe a newer Ace).

### Main workflows

- **Plan:** `/ace-plan` (settle what to build, judge a proposal, prototype)
- **Implement:** `/ace-implement` (build a settled plan, ticket, or refactor test-first)
- **Fix & perf:** `/ace-fix` (diagnose and fix a bug or slowness)
- **Review:** `/ace-review` (check a diff or pull request against spec, coding standards, and auditors)
- **Explain:** `/ace-explain` (how/why code works or pull request explainer)
- **Babysit PRs:** `/ace-babysit-pr` (fix CI, conflicts, and review comments to merge-ready)
- **Clean up & audit:** `/ace-garden` (one focused cleanup) or `/ace-audit` (repo-wide audit into tickets)
- **Setup & tuning:** `/ace-setup` (configure Ace) or `/ace-optimize-factory` (retros, `AGENTS.md`, skills)
- **Automation & building blocks:** `/ace-work-ticket`, `/ace-open-pr`, `/ace-verify`, `/ace-to-ticket`

## Continue

For `"what's next"`, `"continue"`, `"where are we"`, or a ticket or pull request named with no ask, follow [CONTINUE.md](CONTINUE.md) (with [GITHUB_PR.md](shared/github/GITHUB_PR.md) and [TICKET_TRACKER.md](shared/contracts/TICKET_TRACKER.md)).

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Before multi-step work, state your plan in one plain line. Skip steps that do not apply, noting a skip only when expected. Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
