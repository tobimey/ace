# Tickets module (`tickets`)

Connects Ace to your issue tracker in two steps.

## Step 1 of 2 · 🎫 Choose your ticket tracker

Check the git remote to see if the repo is on GitHub.

- **Why:** Lets plans, audits, and automated runs read and file tickets directly. Without a tracker, Ace still works — it just prints tickets in chat.
- **Question:** Where do tickets live? **A)** GitHub Issues (built-in via logged-in `gh` CLI; recommended on GitHub) · **B)** Linear · **C)** Jira · **D)** Another tracker (name it).

## A: GitHub Issues

### Step 2 of 2 · 🏷️ GitHub Issues setup

Ask both questions in one step card.

- **Why:** Enables built-in GitHub Issues in `ace/config.json` and adds workflow labels so you control what agents build (`ace:needs-human` = waiting for you, `ace:ready` = approved for an agent, `ace:working` = in progress, `ace-created` = filed by Ace).
- **Questions:**
  1. **Workflow labels**: **A)** Enable GitHub Issues and create the 4 labels via `gh` (recommended — gates which tickets agents pick up) · **B)** Enable without creating labels.
  2. **Default assignee**: **A)** Leave new tickets unassigned (recommended — open for anyone or an agent to claim) · **B)** Assign to `<gh api user --jq .login>` (or another username).
- **On confirm:** create (from [templates/config.json](templates/config.json), setting `<SCHEMA>` per `settings`) or update `ace/config.json` with `"ticket_tracker": "github-issues"`, create the 4 labels on 1A, and on 2B write `ace/TICKET_TRACKER.md` with a `Defaults` assignee section. Close per [SKILL.md](SKILL.md).

## B, C, or D: Linear, Jira, or another tracker

Inspect available MCP tools, CLIs, or APIs. Draft `ace/TICKET_TRACKER.md` covering every section in [TICKET_TRACKER.md](../ace/shared/contracts/TICKET_TRACKER.md) (modeled on [GITHUB_ISSUES.md](../ace/shared/github/GITHUB_ISSUES.md)). Leave `ticket_tracker` out of `ace/config.json`.

### Step 2 of 2 · 🔌 Confirm `<tracker>` setup

- **Why:** Saves how Ace reads, searches, opens, and updates `<tracker>` tickets across all workflows.
- **Preview:** `Connection` (MCP / CLI / API) · `States` (how `needs-human`, `ready`, `working` map) · `File`: `ace/TICKET_TRACKER.md`.
- **Question:** Save this setup? **A)** Yes, save (recommended) · **B)** Adjust first.
- **On confirm:** write `ace/TICKET_TRACKER.md` and close per [SKILL.md](SKILL.md).
