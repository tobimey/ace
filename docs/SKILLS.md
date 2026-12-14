# Workflows and skills

[Back to README](../README.md)

Ace splits its 15 skills into **6 auto-discovered safe local workflows** (`ace`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`) that work in plain English or `/ace-*` and survive context compaction, plus **9 explicit-only skills** (`disable-model-invocation: true`) that run only when you invoke them.

## Five workflows

```mermaid
flowchart LR
    P["1 · Plan"] --> I["2 · Implement & fix"]
    I --> R["3 · Review"]
    R --> M["4 · Babysit PRs"]
    M --> O["Optimize"]
    O --> P
    A(["5 · Clean up & audit"]) -. tickets .-> I
```

| Workflow | What to say | What Ace does |
|---|---|---|
| **Plan** | `"/ace-plan dark mode for settings"` or `"Should we split X?"` | Ranks directions, challenges a proposal, or prototypes options, settles material decisions with you, and writes a ticket or a temporary plan in `ace/temporary-plans/`. |
| **Implement & fix** | `"/ace-implement this plan"`, `"Fix the login redirect loop"`, or `"Refactor billing"` | Diagnoses unclear bugs or profiles slowness (`ace-fix`), implements test-first (`ace-implement`), runs your checks in `ace/VERIFY.md`, and opens a PR when asked. |
| **Review** | `"/ace-review"` or `"Review PR #12"` | Checks the diff against its spec, your coding standards, code auditors, and custom auditors in `ace/auditors/`. Writes Merge Danger into a PR's description. Fixes (and pushes to a PR) only when you ask, such as `"review PR #12 and fix"`, and posts its report only when you ask it to comment; otherwise it ends by offering the fixes it would make. |
| **Babysit PRs** | `"/ace-babysit-pr #12"` or `"/ace-babysit-pr #12 watch"` | Fixes failing CI, retries a flaky check once, resolves conflicts, and answers review comments until ready for a person to merge. |
| **Clean up & audit** | `"/ace-garden naming src/billing"` or `"/ace-audit security"` | Makes one focused cleanup with behavior unchanged, or audits a domain across the repo and files tickets. |

**Also available:**

- **Explain (`ace-explain`):** Ask `"How does X work?"`, `"Why is Y built this way?"`, or `/ace-explain` for a PR explainer with a code walkthrough (it posts on the pull request only when you ask).
- **Help & continue (`ace`):** Ask `"what can Ace do"`, `"what's set up here"`, or `"what's next"` (or `/ace`) to see where current work stands and which `/ace-*` skill to run next.
- **Improve the setup (`/ace-optimize-factory`):** Run a retro on a session, fix a named agent misbehaviour, check your `AGENTS.md`, or create and edit skills. When the best fix is in Ace itself, it drafts an issue for `tobimey/ace` and files it once you approve the draft.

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

You can steer how fast Ace moves without changing your settings:

- **Fast-track:** `"just build it"` or `"go with your recommendations"` skips optional pauses and remaining planning rounds in `ace-plan`, states assumed defaults in one line, and ends with the `/ace-implement` command for you to run. Planning never starts implementation on its own.
- **Quick fix:** `"quick fix ..."` with a clear root cause skips diagnosis in `ace-fix` and goes straight to a regression test and the fix.
- **Chain to finish:** `"... and open a PR"`, `"... and review it"`, or `"fix and ship"` runs the named trailing steps in `ace-implement` or `ace-fix` without pausing to offer them.

Verification (`ace-verify`), coding standards, and the no-merge rule always stay on.

## Under the hood

Ace ships 15 self-contained skills as one set so they can load each other. Six safe local workflows (`ace`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`) are auto-discovered by the harness; the other nine set `disable-model-invocation: true` (and `agents/openai.yaml` for Codex) so they run only when invoked or called by another skill. Shared auditors, contracts, conventions, and helper scripts live in `skills/ace/shared/`.

<details>
<summary>Show all 15 skills (auto-discovered and explicit-only)</summary>

### Auto-discovered safe local workflows (6)

| Stage | Skill | What it does |
|---|---|---|
| Help & status | `ace` | Answers questions about Ace ("what can Ace do", "what's set up here"), checks where current work stands ("what's next", "continue") via `CONTINUE.md`, and hosts `skills/ace/shared/`. |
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
