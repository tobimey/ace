# Workflows and skills

[Back to README](../README.md)

Ace splits its 15 skills into **6 auto-discovered safe local workflows** (`ace-help`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`) that work in plain English or `/ace-*` and survive context compaction, plus **9 explicit-only skills** (`disable-model-invocation: true`) that run only when you invoke them. See the [README workflow overview](../README.md#how-it-works) for the five-stage loop.

## Direct commands

Safe local workflows work from plain English or `/ace-*`. Invoke explicit-only skills by name:

| | Commands | When |
|---|---|---|
| **Setup & tuning** | `/ace-setup`, `/ace-optimize-factory` | Guided 4-step core setup, `/ace-setup full`, setup modules (`standards`, `settings`, `testing`, `tickets`, `cycle`), or retros and skill/agents-file improvements. |
| **PRs, cleanups, & automation** | `/ace-babysit-pr`, `/ace-audit`, `/ace-garden`, `/ace-work-ticket` | Babysit open PRs, run repo-wide audits, run a focused cleanup, or run unattended jobs from CI, schedules, or cloud agents (`Run ace-review on pull request #12, fix what it allows, and comment on it.`, `Run ace-work-ticket.`, `Run ace-audit security.`, `Run ace-garden naming and open a pull request.`). |
| **Building blocks** | `/ace-verify`, `/ace-open-pr`, `/ace-to-ticket` | Run verification, open a PR, or slice/open tickets directly when you want one step on its own. |

> [!TIP]
> In Codex, type `$ace-setup`; in OpenCode (V2), type `@ace-setup` (or plain words like `Run ace-setup`).

## Steering the pace

For native multiple-choice questions, Ace puts its preferred option first, labels it `(recommended)`, and explains why in one sentence.

You can steer how fast Ace moves without changing your settings:

- **Fast-track:** `"just build it"` or `"go with your recommendations"` skips optional pauses and remaining planning rounds in `ace-plan`, states assumed defaults in one line, and ends with the `/ace-implement` command for you to run. Planning never starts implementation on its own.
- **Quick fix:** `"quick fix ..."` with a clear root cause skips diagnosis in `ace-fix` and goes straight to a regression test and the fix.
- **Chain to finish:** `"... and open a PR"`, `"... and review it"`, or `"fix and ship"` runs the named trailing steps in `ace-implement` or `ace-fix` without pausing to offer them.

Verification (`ace-verify`), coding standards, and the no-merge rule always stay on.

## Under the hood

Ace ships 15 self-contained skills as one set so they can load each other. Six safe local workflows (`ace-help`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`) are auto-discovered by the harness; the other nine set `disable-model-invocation: true` (and `agents/openai.yaml` for Codex) so they run only when invoked or called by another skill. Shared auditors, contracts, canonical shared rules (synced inline into skills to avoid extra reads), and helper scripts live in `skills/ace-help/shared/`.

<details>
<summary>Show all 15 skills (auto-discovered and explicit-only)</summary>

### Auto-discovered safe local workflows (6)

| Stage | Skill | What it does |
|---|---|---|
| Help | `ace-help` | Explains what Ace can do, what is set up in this project, and how to configure it. Also hosts `skills/ace-help/shared/`. |
| Plan | `ace-plan` | Settles what to build (decisions and behavior): ranks directions against your goal, judges a proposed change, prototypes quick sketches, asks only open material decisions, and writes the plan into a ticket or `ace/temporary-plans/` before handing off to `ace-implement`. |
| Implement | `ace-implement` | Implements a settled plan, spec, ticket, or refactor test-first, runs the coding-standards auditor and `ace-verify`, and chains `ace-open-pr` or `ace-review` when asked. |
| Fix & perf | `ace-fix` | Fixes bugs and performance issues: uses `DIAGNOSE.md` for unclear bugs, `PERF.md` for measurement and profiling, regression tests, `ace-implement`, and `ace-verify`. |
| Review | `ace-review` | Checks the change against its ticket (**spec**), your coding standards (**standards**), its code (**code**), and your custom auditors in `ace/auditors/`, then re-checks each finding against the code. Changes no code unless asked to fix and posts no comment unless asked to comment, in chat and in runners alike. Writes Merge Danger on PRs. |
| Explain | `ace-explain` | Explains how code works and why. For a pull request it can post an explainer with a code walkthrough. |

### Explicit-only skills (9)

| Skill | What it does |
|---|---|
| `ace-babysit-pr` | Uses a temporary worktree on a dirty tree or another branch. Gets open pull requests ready: fixes failing checks, retries a flaky one once, resolves conflicts, and answers review threads, requested changes, `ace-review` findings, and member comments that start with `Ace` (such as `Ace, rename this.`). Other comments are left alone. It asks in a questions comment, and you answer with `Ace, ...`. Never merges. |
| `ace-audit` | Audits the whole codebase per domain (security, logic, performance, architecture, health, and custom auditors), re-checks each finding against the code, and files up to three tickets per domain by default. |
| `ace-garden` | Makes one small cleanup per run, below an audit's bar, on a topic and scope you pick (`naming`, `comments`, `tests`, `mutants`, `pass-through`, `deps`, or a custom auditor) with behavior unchanged. |
| `ace-work-ticket` | Takes the next ready ticket, runs `ace-implement` (or `ace-fix`) and `ace-open-pr`, skips tickets covered by an open PR, and rejects tickets that are already done or wrong with evidence. |
| `ace-optimize-factory` | Creates and edits skills, runs a retro on a session, fixes one named misbehaviour, or checks the agents file. Drafts an issue on `tobimey/ace` when the fix belongs in Ace. |
| `ace-setup` | Guides you through setting up Ace: 4 core steps, optional add-ons (`standards`, `settings`, `testing`, `tickets`, `cycle`), `full`, or updating an existing setup. |
| `ace-verify` | Proves the current change works by running the checks in `ace/VERIFY.md` with `ace/check.sh` and observing changed behavior. |
| `ace-open-pr` | Opens a GitHub pull request within `pull_requests.max_added_lines`, copying temporary plans and verify proposals into the body. |
| `ace-to-ticket` | Turns a spec into one ticket or vertical sub-tickets, or opens a single ticket in the shared Ace shape. |

</details>
