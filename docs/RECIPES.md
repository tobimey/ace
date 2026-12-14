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

Each workflow below sets a git identity for commits and runs a single agent CLI step (`claude -p --allowedTools ... "$PROMPT"`). `--allowedTools` only lets the job run without asking; it is not a sandbox. `Bash(bash:*)`, which Ace's helper scripts need, and `Bash(git:*)` can run any code, so the real limits are the job's token permissions, skipping fork PRs, and a throwaway runner. Swap that one line for your preferred agent CLI or official action (such as `codex exec "$PROMPT"`, `opencode run "$PROMPT"`, `anthropics/claude-code-action`, or `openai/codex-action`) with matching scoped tool permissions.

Store your provider API key as a repository secret (for example `ANTHROPIC_API_KEY` or `OPENAI_API_KEY`). Ace itself needs no token: it uses whatever `gh` and `git` are logged in with. On a GitHub Actions runner, the recipes log them in with `secrets.ACE_GH_TOKEN` if you set one, else the built-in `GITHUB_TOKEN`.

> [!IMPORTANT]
> GitHub starts no workflows for events made with the built-in `GITHUB_TOKEN`. With it, each job works on its own, but a pull request opened by the ticket worker gets no Ace review or CI, and fixes the review pushes get no CI. To chain the jobs, create a GitHub App or fine-grained personal access token with contents, pull requests, and issues write access, and store it as the `ACE_GH_TOKEN` repository secret. Without it, the ticket worker also needs **Settings → Actions → General → Allow GitHub Actions to create and approve pull requests**.

### PR review with Merge Danger (`.github/workflows/ace-review.yml`)

Runs once when a pull request opens or is marked ready, posts the review comment, pushes safe fixes allowed by `ace/config.json`, and updates Merge Danger in the PR description. Skips fork PRs.

```yaml
name: Ace PR Review

on:
  pull_request:
    types: [opened, ready_for_review]

permissions:
  contents: write
  issues: read
  pull-requests: write

jobs:
  review:
    if: github.event.pull_request.draft == false && github.event.pull_request.head.repo.full_name == github.repository
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          ref: ${{ github.event.pull_request.head.ref }}
          fetch-depth: 0

      - name: Set git identity
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

      - name: Run Ace review
        env:
          GH_TOKEN: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
          PR_NUMBER: ${{ github.event.pull_request.number }}
        run: |
          # Swap this command for your agent CLI or official GitHub Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-review on pull request #${PR_NUMBER}, fix what it allows, and comment on it."
```

> [!TIP]
> To also post a PR explainer with a code walkthrough, change the prompt to:
> `Run ace-review on pull request #${PR_NUMBER}, fix what it allows, and comment on it. Then run ace-explain to post a pull request explainer.`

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
          token: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          fetch-depth: 0

      - name: Set git identity
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

      - name: Work next ready ticket
        env:
          GH_TOKEN: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
        run: |
          # Swap this command for your agent CLI or official GitHub Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-work-ticket."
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
          GH_TOKEN: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
          DOMAIN: ${{ inputs.domain || 'security' }}
        run: |
          # Swap this command for your agent CLI or official GitHub Action (read-only code access plus gh/bash for tickets).
          claude -p --allowedTools "Read,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*)" "Run ace-audit ${DOMAIN}."
```

### Scheduled garden (`.github/workflows/ace-garden.yml`)

Runs one small behavior-preserving cleanup per week (rotating across built-in topics by default, or running the topic you pick) and opens a verified pull request when a clean fix exists. Needs no ticket tracker.

```yaml
name: Ace Scheduled Garden

on:
  schedule:
    - cron: "0 6 * * 3"
  workflow_dispatch:
    inputs:
      topic:
        description: "Garden topic (naming, comments, tests, mutants, pass-through, deps, or a custom auditor; blank rotates weekly)"
        required: false

concurrency:
  group: ace-garden
  cancel-in-progress: false

permissions:
  contents: write
  pull-requests: write

jobs:
  garden:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          token: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          fetch-depth: 0

      - name: Set git identity
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

      - name: Run Ace garden
        env:
          GH_TOKEN: ${{ secrets.ACE_GH_TOKEN || secrets.GITHUB_TOKEN }}
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          ACE_MODEL: claude-sonnet-4-6
          INPUT_TOPIC: ${{ inputs.topic }}
        run: |
          TOPICS=(naming comments tests pass-through deps)
          TOPIC="${INPUT_TOPIC:-${TOPICS[$((10#$(date +%V) % ${#TOPICS[@]}))]}}"
          # Swap this command for your agent CLI or official GitHub Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-garden ${TOPIC} and open a pull request."
```

---

## 2. Cloud agent UIs

If you use a hosted agent hooked directly into GitHub (such as Cursor Cloud Agents, Codex Cloud, Claude Code Web, or another cloud runner), paste these triggers and prompts into its automation rules:

| Job | Trigger | Prompt to paste | Notes |
|---|---|---|---|
| **PR review** | PR opened or marked ready (same-repo PRs) | `Run ace-review on the pull request this run was started for, fix what it allows, and comment on it.` | Run once per PR so review and babysit stay out of a loop. Use a different model than the author model. |
| **PR babysit** | PR CI failed, review posted, or a comment that starts with `Ace` | `Run ace-babysit-pr on the pull request this run was started for.` | Fixes CI, merges conflicts, answers comments, and stops when a person must decide. |
| **Ticket worker** | Schedule or `ace:ready` label | `Run ace-work-ticket.` | Limit concurrency to 1 run at a time. Add `Open the pull request as a draft.` if you prefer drafts. |
| **Scheduled audit** | Weekly schedule | `Run ace-audit security.` | Swap `security` for `logic`, `performance`, `architecture`, `health`, or a custom auditor in `ace/auditors/`. |
| **Scheduled garden** | Weekly schedule | `Run ace-garden naming and open a pull request.` | Swap `naming` for `comments`, `tests`, `mutants`, `pass-through`, `deps`, or a custom auditor in `ace/auditors/`. |

Cloud agents that pick their own branch or open pull requests themselves need no setup: Ace follows the agent's branch and pull request flow. If your cloud runner has a fixed prompt, restricted token permissions, or posts comments under a personal account, record those overrides in `ace/CYCLE.md` via `/ace-setup cycle`. Ace applies them when a prompt starts with `Runner: <name>.` or when the runner's `Detect` line matches, such as an env var only that runner sets.

---

## 3. Local and scheduled CLI

Run any Ace job straight from your terminal or a local cron / launchd job:

```sh
# Babysit the current branch's PR until checks are green or a person is needed
claude -p "Run ace-babysit-pr on PR #12 in watch mode."

# Review a PR on a different model than the one that built it
codex exec "Run ace-review on pull request #12, fix what it allows, and comment on it."

# Work the next ready ticket locally
claude -p "Run ace-work-ticket."

# Run a security audit and file up to 3 tickets
claude -p "Run ace-audit security."

# Run one focused cleanup and open a verified pull request
claude -p "Run ace-garden naming and open a pull request."
```

Headless CLIs ask before shell commands, and nobody answers. Allow the commands Ace runs (`git`, `gh`, `bash` for its helper scripts, and your verify checks) in your CLI's settings or `--allowedTools` flag, and run headless jobs in an isolated container or VM as a non-root user.

Set `ACE_MODEL` in your environment if your CLI does not expose the model id automatically, so posted comments and PRs show which model wrote them.
