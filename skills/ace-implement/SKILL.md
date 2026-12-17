---
name: ace-implement
description: "Use when implementing a settled plan, spec, ticket, or multi-step refactor (keeping behavior the same). Skip for trivial, fully specified one-line edits; use ace-fix for bugs."
---

# Implement

Implement a plan, spec, ticket, or refactor with the smallest change that does the job. Follow Conventions below. Done means each planned behavior works and has a test, nothing outside scope was built, coding standards and `ace-verify` pass, and any requested PR or review step finished.

## Requires

- `ace-plan`
- `ace-verify`
- `ace-open-pr`
- `ace-review`

## Approach

Aim for ambitious ideas, simple systems, and software that feels obvious.

- Question existing complexity; remove it when its reason no longer holds.
- Make the change easy, then make the easy change. Refactor first with tests green, then add behavior; keep the two steps apart.
- Across several layers, get one thin path working end to end first, then fill in the rest.

## Constraints

- **Small `S`-edit shortcut:** For a small, obvious change across one to a few files, edit directly, check `ace/CODING_STANDARDS.md`, run `bash ace/check.sh` (or `ace/VERIFY.md` / CI checks when absent), and jump to step 6.
- Build only what the plan asks for; name anything else noticed in the summary.
- Fit in one pull request: check [diff-budget.sh](../ace/shared/scripts/diff-budget.sh) against `pull_requests.max_added_lines`. If the plan clearly needs more or nears the budget with work left, stop and propose where to cut, asking per Questions below.
- Leave changes uncommitted unless the user asked to open a pull request.
- Look up facts in the code yourself. Ask only for open material decisions.
- Give each planned behavior and edge case a test at the public interface (focused unit tests only for tricky internal logic or legacy seams). For a rule over many inputs (round trips, sorting, totals), write a property test when the project has a library for it; otherwise suggest `/ace-setup testing` once in the summary.
- Run only the coding-standards auditor on your own diff; leave spec, code, and custom auditors to `ace-review` (best on another model).
- When the plan contradicts a ticket, an ADR in `ace/adrs/` (read those covering the touched code), a doc, or a comment, follow the plan and update/delete contradicted docs or comments in the same change. For a contradicted ADR, set Status to `Superseded by <plan or ticket>` and leave the rest intact.

## Workflow

1. **Read inputs.** If the message names a ticket, read it and its comments per `ace/TICKET_TRACKER.md`. If it names a file in `ace/temporary-plans/`, read it as the plan. If open material decisions remain (behavior, UX, data shape, or public contracts), run [ace-plan](../ace-plan/SKILL.md) on them first (single-ticket mode for a named ticket; return decisions only), then continue here; for low-stakes reversible details, state defaults in one line and proceed. List each planned behavior (for a refactor, the existing behaviors of the touched code).
2. **Design.** Pick the smallest shape that makes correct behavior unsurprising.
3. **Build in slices.** For each behavior:
   1. Write a test and run it (confirm failure first for bug fixes or non-trivial logic; confirm pass or reuse existing test for kept behavior).
   2. Write the least code that makes it pass. When the test never failed, break that code once (undo it or flip a condition), see the test fail, and restore it.
   3. Clean up while tests stay green.

   Skip a test when there is no logic to test (layout, config, wiring) or no verify file has a test command; name skipped tests in the summary.

4. **Standards auditor.** Scan the diff per Before scanning, Find, and Drop in [STANDARDS.md](../ace/shared/auditors/STANDARDS.md) and fix each finding without changing behavior.
5. **Verify.** Follow [ace-verify](../ace-verify/SKILL.md), which fixes failures within its retry caps. When it stops on a cap, report what failed in Finish and open no pull request.
6. **Finish.** Give one short summary (what changed, passing checks in one line, plus app/screenshot proof, skipped tests, standards fixes, omissions, or verify proposals). Stop here when asked to implement only. Run [ace-open-pr](../ace-open-pr/SKILL.md) if asked to ship or open a pull request, and [ace-review](../ace-review/SKILL.md) if asked to review. Otherwise follow `ace/CYCLE.md` or end with `Next: /ace-open-pr, or /ace-review (best on another model)`.

<!-- sync:questions -->

## Questions

Use the harness's native question tool for multiple-choice chat decisions only when it always offers a free-text answer next to the choices (keep `❓` or step emojis where supported, recommended choice first, short labels). Otherwise, and in posted tickets or PR comments, use one numbered question per decision, blank lines between parts, no fence or heading:

**❓ 1 - <question title>**

<question body>

- **A)** <choice>
- **B)** <choice>

➡️ <recommended answer>

Keep bodies to one or two short sentences, choices to one short bullet, and recommendations to one sentence. Keep commands, file drafts, and long lists out of bodies (write drafts and name paths, or show a compact list). Omit choices for open questions. Define specialist terms inline.

<!-- /sync:questions -->

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](../ace/shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Before multi-step work, state your plan in one plain line. Skip steps that do not apply, noting a skip only when expected. Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
