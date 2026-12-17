---
name: ace-garden
description: Makes one small cleanup in one scope, for a topic such as naming, comments, tautological tests, unguarded code (mutants), pass-through code, outdated dependencies, or a custom auditor in ace/auditors/.
disable-model-invocation: true
---

# Garden

Make one small cleanup for the topic the caller names, in one scope, with behavior unchanged. Follow Conventions below. Done means one finding is fixed and `ace-implement` passed (plus `ace-open-pr` when asked), or no finding has a clean fix and the report names up to three candidates.

## Requires

- `ace-implement`
- `ace-open-pr`
- `ace-plan`, for its [ADR.md](../ace-plan/ADR.md)

## Topics

- [Naming](NAMING.md): names that hide why a thing exists or what it does.
- [Comments](COMMENTS.md): tautological, stale, or excuse comments and unjustified suppressions.
- [Tests](TESTS.md): tests that cannot fail.
- [Mutants](MUTANTS.md): code no test guards, found by the mutation tool in "Deep checks".
- [Pass-through](PASS_THROUGH.md): wrappers and values that only forward.
- [Deps](DEPS.md): outdated dependencies, bumped as one batch.
- Custom: each auditor in `ace/auditors/`, by its name, such as `caching` for `ace/auditors/CACHING.md`. Read with defaults from [CUSTOM.md](../ace/shared/auditors/CUSTOM.md); its Before scanning, Find, and Drop sections serve as the topic file, and the fix is the smallest change that clears the finding. An auditor that says every finding needs a person runs as a report.

## Constraints

- Fix one finding per run: one cluster of names, one file's comments, one test file, one wrapper or chain, or one batch of bumps. Leave the rest to later runs.
- Change only the code the fix needs. Behavior stays the same.
- Skip the paths the coding standards mark out of scope.
- Start from a clean working tree. When it holds unrelated changes, stop and say so.
- Report a finding as a candidate when its fix needs a product decision, changes a public interface or stored data, or spans several features.
- When the caller asks for a report, change no file: list every kept finding, clearest fix first, after step 3.

## Workflow

1. **Pick the topic and scope.** Run the topic the caller names; when none is named, list the topics and stop. The scope is the folder, feature, or files the caller names, else the folder most changed in recent commit history. Deps always covers the whole repository.
2. **Scan.** Read the topic file, do its Before scanning section, then find what its Find section lists in the scope.
3. **Drop and pick.** Apply its Drop section. Pick the finding with the clearest fix, not the biggest. When none has a clean fix, report up to three candidates and stop.
4. **Fix.** Follow `ace-implement` with the fix as the plan (implement only), per the topic's Fix section. When the fix outgrows the constraints, revert it, report it as a candidate, and stop. If the fix passed and the caller asked to open a pull request, run [ace-open-pr](../ace-open-pr/SKILL.md).

## Report

Omit empty lines (such as Candidates when none exist), and fold Checks into one short line when everything passed.

```
Topic: <topic>, scope: <folder or files>
Fixed: <path and what was wrong, or "nothing">
Change: <what changed, by file>
Candidates for later runs: <path and why>
Checks: <the ace-implement summary>
```

A topic's Report section replaces Change.

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](../ace/shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Before multi-step work, state your plan in one plain line. Skip steps that do not apply, noting a skip only when expected. Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
