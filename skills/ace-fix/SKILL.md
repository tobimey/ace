---
name: ace-fix
description: "Use when fixing or investigating a bug (something behaves wrong) or a performance problem (works right but too slow; bug beats perf when both apply). Skip for trivial, fully specified one-line typos or dictated edits."
---

# Ace fix

Diagnose and fix a bug or performance problem. Follow Conventions below. Done means the cause is fixed with a regression test (or measured speedup), coding standards and `ace-verify` pass, and any requested PR or review step finished.

## Requires

- `ace-implement`
- `ace-verify`
- `ace-open-pr`
- `ace-review`

## Constraints

- **Read-only on bare reports:** When the message only reports a symptom ("login is broken", "search is slow") without asking to fix it, find the cause (or measure it), propose the fix, and offer to apply it per Questions below without editing product files.
- **Small `S` fix shortcut:** When the root cause and fix are obvious across one to a few files, write a failing regression test first (skip only with no seam, naming why), apply the fix directly, check `ace/CODING_STANDARDS.md`, run `bash ace/check.sh` (or `ace/VERIFY.md` / CI checks when absent), and jump to Finish.
- **Claim a ready ticket:** Before editing for a ticket in the ready state, check out `ace/ticket-REF` when on the default branch, then move it to working and comment that `ace-fix` works on your branch.

## Workflow

1. **Find the cause:**
   - If the problem is slowness with correct results, follow [PERF.md](PERF.md) and then jump to Finish.
   - If the root cause is clear from the report, error, or code, skip diagnosis.
   - Otherwise follow [DIAGNOSE.md](DIAGNOSE.md) (using [DEFAULTS.md](../ace-verify/DEFAULTS.md) for browser checks). If no loop goes red, report what it tried and stop.
2. **Fix with a regression test:** Run [ace-implement](../ace-implement/SKILL.md) with the cause or diagnosis as the plan (implement only). Start with a failing regression test at the diagnosed or public seam (skip only with no seam, and say why).
3. **Finish:**
   - If the user asked to open a pull request or ship, run [ace-open-pr](../ace-open-pr/SKILL.md).
   - If the user asked to review it, run [ace-review](../ace-review/SKILL.md).
   - Otherwise follow `ace/CYCLE.md` (Build section) or end with one `Next:` line (such as `Next: /ace-open-pr, or /ace-review (best on another model)`).

<!-- sync:questions -->

## Questions

Use the harness's native question tool for multiple-choice chat decisions only when it always offers a free-text answer next to the choices (keep `❓` or step emojis where supported, recommended choice first, short labels). Otherwise, and in posted tickets or PR comments, use one numbered question per decision, blank lines between parts, no fence or heading:

**❓ 1 - <question title>**

<question body>

- **A)** <choice>
- **B)** <choice>

➡️ <recommended answer>

Keep bodies to one or two short sentences, choices to one short bullet, and recommendations to one sentence. Keep commands, file drafts, and long lists out of bodies (write drafts and name paths, or show a compact list).

<!-- /sync:questions -->

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](../ace-help/shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
