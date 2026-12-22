# Tickets and automation

[Back to README](../README.md)

Ace works in interactive chat with no ticket tracker or runner. When you are ready to run Ace on a backlog or from CI, configure tickets (`/ace-setup tickets`) and automated runs (`/ace-setup cycle`).

> [!NOTE]
> On public repositories, trigger automated PR reviews only for trusted contributors or via a manual label, and keep write tokens off untrusted fork PRs. Ace skips edits on forks, ignores comments from outside contributors, and leaves control files (`.github/workflows/`, `AGENTS.md`, `CLAUDE.md`, `ace/`, `.agents/`, `.claude/`) untouched.

## Ticket states

```mermaid
stateDiagram-v2
    direction LR
    [*] --> needs_human: agent opens ticket
    needs_human --> ready: person (or agent, per settings)
    ready --> working: ace-work-ticket, ace-implement, or ace-fix claims it
    ready --> needs_human: rejected, unclear, or too big
    ready --> [*]: rejected and closed, per settings
    working --> needs_human: stuck, asks a question
    working --> needs_human: run died, or pull request closed unmerged
    working --> [*]: pull request merges and closes it
```

`ace-work-ticket` claims a ready ticket and sets it `working`, one run at a time. `ace-implement` and `ace-fix` claim a ready ticket the same way. Setting a ticket ready approves its text, whoever wrote it. If an outside author edits it afterwards, the worker sends it back to a person. The ticket stays `working` until its pull request merges and closes it. When a worker run dies, or a person closes the pull request unmerged, the next run sends the ticket back to `needs-human` with a comment saying why, once the claim is 90 minutes old. It leaves a ticket you are building in chat alone. A worker that stops pushes its unfinished work and links it in the ticket.

On GitHub Issues, the states are the labels `ace:needs-human`, `ace:ready`, and `ace:working`, and a ticket with high Risk also gets `ace-risk-high` (earlier versions used `risk:high`; Ace renames it on the next high-Risk ticket). A ticket with no state label is outside the agent queue, such as one a person builds.

For another tracker (such as Linear or Jira), `ace/TICKET_TRACKER.md` describes how Ace reads, searches, opens, and updates tickets and maps each state.

## Model attribution

Everything Ace posts, such as a pull request, a review comment, or a ticket, starts with a line naming the model that wrote it, such as `Model: claude-sonnet-4-6` (or `Model: unknown` when the harness exposes no id). A runner can set it with `ACE_MODEL`.

Every ticket and pull request Ace opens also gets the permanent label `ace-created`, also when you asked for it in chat, so you can filter for Ace's work. It says who opened a ticket; the `ace:` state labels say whose turn it is.

## Running Ace with no person

Ace works with any runner: GitHub Actions, cloud agent UIs (such as Cursor Cloud Agents, Codex Cloud, or Claude Code Web), local CLI loops, a VPS, or a container that starts fresh each run. It needs only a clone with the committed skills, `git`, `bash`, `gh` (logged in), `jq`, a git identity for commits, and permission to run shell commands without a person approving each one. When a cloud agent sets its own branch or opens its own pull requests, Ace follows it. See [Runner recipes](RECIPES.md) for copy-paste setups, or run `/ace-setup cycle` to record triggers in `ace/CYCLE.md` and optionally scaffold GitHub Actions workflows.

Common runner prompts:

- **PR review:** `Run ace-review on pull request #12, fix what it allows, and comment on it.` For review stages, such as one per label, name the auditors: `Run ace-review on pull request #12 with the spec auditor, fix what it allows, and comment on it.` Each set of auditors keeps its own comment. Leave out `fix what it allows` for a review that changes no code.
- **Ticket worker:** `Run ace-work-ticket.` (or `Run ace-work-ticket. Open the pull request as a draft.`). Run at most one ticket worker at a time.
- **Scheduled audit:** `Run ace-audit security.` (or another domain: `logic`, `performance`, `architecture`, `health`, or a custom auditor in `ace/auditors/`).
- **Scheduled garden:** `Run ace-garden naming and open a pull request.` (or another topic: `comments`, `tests`, `mutants`, `pass-through`, `deps`, or a custom auditor in `ace/auditors/`). Needs no ticket tracker.
- **PR explainer:** Add `ace-explain` to your review step to post a code walkthrough on every pull request.

Leave every merge to a person. Ace stops at an open pull request.
