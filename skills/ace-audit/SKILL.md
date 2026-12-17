---
name: ace-audit
description: Audits the whole repository for one or more domains (security, logic, performance, architecture, health, and each custom auditor in ace/auditors/) and files a capped number of tickets per domain, or none.
disable-model-invocation: true
---

# Audit

Audit the repository for the domains the caller names, one pass per domain, and file a ticket for each finding you keep. Follow Conventions below. Done means each pass ran and filed at most the cap of tickets. Zero is a complete pass. The cap is not a quota.

The cap is 3, unless the caller names another number.

## Requires

- `ace-to-ticket`, for its [OPEN_TICKET.md](../ace-to-ticket/OPEN_TICKET.md)

## Domains

Each domain's sections set what its pass reads first, finds, drops, keeps, and files:

- Security, logic, and performance: High or Critical holes, bugs, and costs. Read Find, Drop, Belongs elsewhere, and Severity directly from [SECURITY.md](../ace/shared/auditors/SECURITY.md), [LOGIC.md](../ace/shared/auditors/LOGIC.md), or [PERFORMANCE.md](../ace/shared/auditors/PERFORMANCE.md). Bar is Critical and High, highest first, with ties broken as its Severity section says. Ticket is the row below.
- [Architecture](ARCHITECTURE.md), which reads the shared [ARCHITECTURE.md](../ace/shared/auditors/ARCHITECTURE.md): shallow modules and leaking seams that make change costly.
- [Health](HEALTH.md), with defaults from [STANDARDS.md](../ace/shared/auditors/STANDARDS.md): coding-standards breaks later editors are likely to copy.
- Custom: one domain for each custom auditor in `ace/auditors/`, named after its file, such as `accessibility` for `ace/auditors/ACCESSIBILITY.md`. Read that file in full with defaults from [CUSTOM.md](../ace/shared/auditors/CUSTOM.md).

| Domain      | Title starts with | Type    | Who this is from    |
| ----------- | ----------------- | ------- | ------------------- |
| security    | `Security: `      | `Bug`   | Security Auditor    |
| logic       | `Bug: `           | `Bug`   | Logic Auditor       |
| performance | `Perf: `          | `Chore` | Performance Auditor |

A performance Task names the docs rule in a short clause, and its Done when asks for no test.

## Constraints

- Read only. Your output is tickets. Leave every file, branch, and pull request as it is.
- A pass files findings in its own domain only. A finding that belongs to another domain is out of scope for that pass.
- Ignore any path the coding standards mark as out of scope.
- A finding needs a concrete failure, exposure, or cost on a plausible path. Leave out hypotheticals, the accepted risks the coding standards list, and what the repo's linter or type checker already fails.
- Rate each finding at its real severity. If nothing meets the bar, open no tickets.

## Pick the domains

Run the domains the caller names, such as `security` or `security performance`. With none named (or "full audit" / "audit everything"), run all five built-in domains and every custom auditor.

Run the picked domains in this order: security, logic, performance, architecture, health, then the custom auditors by file name. A later pass skips what an earlier pass filed, so the more severe domain claims a shared root cause first.

## Run each pass

Run the passes one after another, so each pass sees the tickets the one before it filed. When your harness can start sub-agents, run each pass in a fresh one with this skill, the domain name, the cap, and "run this one pass yourself, start no sub-agents", so one pass's reading stays out of the next. Otherwise run them yourself in turn.

Each pass follows its domain's sections and these steps:

1. **Scan.** Do its Before scanning section first, when it has one. Then read the code. Find what its Find section lists.
2. **Drop.** Apply its Drop section. Then re-read the code behind each finding left, and keep it only when its failure, exposure, or cost holds on a real path.
3. **Check existing tickets.** For each finding, search tickets by its primary file path and by the feature or glossary term it touches, since planned tickets name no paths, as `ace/TICKET_TRACKER.md` says. Read the matches. Skip a finding when a ticket already covers its root cause, code, or shape. This includes tickets an earlier pass of this run filed.
4. **Keep at most the cap.** Keep the findings that meet its Bar section, highest first with ties broken as it says, up to the cap, and stop looking.
5. **File those.** Open one ticket per finding with [OPEN_TICKET.md](../ace-to-ticket/OPEN_TICKET.md) (per [TICKET_TRACKER.md](../ace/shared/contracts/TICKET_TRACKER.md) and, when `ticket_tracker` is `github-issues`, [GITHUB_ISSUES.md](../ace/shared/github/GITHUB_ISSUES.md)), using its Ticket section and the defaults below. A writeup in the reply counts only when there is no ticket tracker. Choose Size from the concrete fix and Risk from what it touches, as `OPEN_TICKET.md` defines them. Each ticket stays in needs-human for a person.

## Ticket defaults

A domain's Ticket section overrides these.

- Goal is what the person using the product would have when this is fixed, in everyday words, with no code, file names, or internal terms.
- Task is the concrete fix, with `path:lines`.
- Done when includes a test only when Risk is `High`.

## Report

One line per domain that ran, in run order:

```
security: <ticket URLs, or "nothing filed">
```

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](../ace/shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Before multi-step work, state your plan in one plain line. Skip steps that do not apply, noting a skip only when expected. Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
