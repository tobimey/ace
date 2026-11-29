# Runner recipes

[Back to README](../README.md) · [Tickets and automation](AUTOMATION.md)

Ace skills are plain prompts, so they work in any runner you already use. Pick the setup that matches your stack:

1. [GitHub Actions](#1-github-actions) (universal baseline, copy into `.github/workflows/`)
2. [Cloud agent UIs](#2-cloud-agent-uis) (Cursor Cloud Agents, Codex Cloud, Claude Code Web, and similar)
3. [Local and scheduled CLI](#3-local-and-scheduled-cli) (run from your machine or a cron host)

Run `/ace-setup cycle` to record your active jobs in `ace/CYCLE.md` (and optionally scaffold the GitHub Actions files below).

> [!NOTE]
> On public repositories, trigger automated PR reviews only for trusted contributors or via a manual label, and keep write tokens off untrusted fork PRs. The GitHub Actions recipes below skip fork PRs by default.

---

## 1. GitHub Actions

Each workflow below uses a single agent CLI step (`claude -p "$PROMPT"`). Swap that one line for your preferred agent CLI or official action (such as `codex exec "$PROMPT"`, `opencode run "$PROMPT"`, `anthropics/claude-code-action`, or `openai/codex-action`).

Store your provider API key as a repository secret (for example `ANTHROPIC_API_KEY` or `OPENAI_API_KEY`). Ace uses `GITHUB_TOKEN` through `gh` and asks for no separate Ace token.

### PR review with Merge Danger (`.github/workflows/ace-review.yml`)

Runs once when a pull request opens or is marked ready, posts the review comment, pushes safe fixes allowed by `ace/config.json`, and updates Merge Danger in the PR description. Skips fork PRs.

```yaml
name: Ace PR Review

on:
  pull_request:
    types: [opened, ready_for_review]

permissions:
  contents: write
  pull-requests: write

jobs:
  review:
    if: github.event.pull_request.draft == false && github.event.pull_request.head.repo.full_name == github.repository
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.pull_request.head.ref }}
          fetch-depth: 0

      - name: Run Ace review
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
          PR_NUMBER: ${{ github.event.pull_request.number }}
        run: |
          # Swap this command for your agent CLI or official GitHub Action.
          claude -p "Review pull request #${PR_NUMBER} and comment on it."
```

> [!TIP]
> To also post a PR explainer with a walkthrough and quiz, change the prompt to:
> `Review pull request #${PR_NUMBER} and comment on it. Then post a pull request explainer.`

### Ticket worker (`.github/workflows/ace-work-ticket.yml`)

Picks the next `ace:ready` ticket, implements it, verifies it, and opens a pull request. Uses `concurrency` so at most one worker runs at a time.

```yaml
name: Ace Ticket Worker

on:
  schedule:
    - cron: "0 */4 * * *"
  workflow_dispatch:

concurrency:
  group: ace-work-ticket
  cancel-in-progress: false

permissions:
  contents: write
  issues: write
  pull-requests: write

jobs:
  work-ticket:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Work next ready ticket
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
        run: |
          # Swap this command for your agent CLI or official GitHub Action.
          claude -p "Run ace-work-ticket."
```

### Scheduled repo audit (`.github/workflows/ace-audit.yml`)

Scans one domain per scheduled run and files up to 3 `ace:needs-human` tickets for a person to triage. Read-only on code.

```yaml
name: Ace Scheduled Audit

on:
  schedule:
    - cron: "0 6 * * 1"
  workflow_dispatch:
    inputs:
      domain:
        description: "Audit domain (security, logic, performance, architecture, health)"
        default: "security"
        required: true

permissions:
  contents: read
  issues: write

jobs:
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Run Ace audit
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
          DOMAIN: ${{ inputs.domain || 'security' }}
        run: |
          # Swap this command for your agent CLI or official GitHub Action.
          claude -p "Run ace-audit ${DOMAIN}."
```

---

## 2. Cloud agent UIs

If you use a hosted agent hooked directly into GitHub (such as Cursor Cloud Agents, Codex Cloud, Claude Code Web, or another cloud runner), paste these triggers and prompts into its automation rules:

| Job | Trigger | Prompt to paste | Notes |
|---|---|---|---|
| **PR review** | PR opened or marked ready (same-repo PRs) | `Review the pull request this run was started for and comment on it.` | Run once per PR so review and babysit stay out of a loop. Use a different model than the author model. |
| **PR babysit** | PR CI failed or review comment posted | `Run ace-babysit-pr on the pull request this run was started for.` | Fixes CI, merges conflicts, answers comments, and stops when a person must decide. |
| **Ticket worker** | Schedule or `ace:ready` label | `Run ace-work-ticket.` | Limit concurrency to 1 run at a time. Add `Open the pull request as a draft.` if you prefer drafts. |
| **Scheduled audit** | Weekly schedule | `Run ace-audit security.` | Swap `security` for `logic`, `performance`, `architecture`, `health`, or a custom check in `ace/checks/`. |

If your cloud runner has a fixed prompt, restricted token permissions, or posts comments under a personal account, record those overrides in `ace/CYCLE.md` via `/ace-setup cycle` and prefix its prompt with `Runner: <name>.`.

---

## 3. Local and scheduled CLI

Run any Ace job straight from your terminal or a local cron / launchd job:

```sh
# Babysit the current branch's PR until checks are green or a person is needed
claude -p "Watch PR #12 until it is green"

# Review a PR on a different model than the one that built it
codex exec "Review pull request #12 and comment on it."

# Work the next ready ticket locally
claude -p "Run ace-work-ticket."

# Run a security audit and file up to 3 tickets
claude -p "Run ace-audit security."
```

Set `ACE_MODEL` in your environment if your CLI does not expose the model id automatically, so posted comments and PRs show which model wrote them.
