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

Each workflow below runs a single agent CLI step (`claude -p --allowedTools ... "$PROMPT"`), with write workflows also setting a git identity for commits. `--allowedTools` only lets the job run without asking; it is not a sandbox. `Bash(bash:*)`, which Ace's helper scripts need, and `Bash(git:*)` can run any code, so the real limits are the job's token permissions, skipping fork PRs, and a throwaway runner. Swap that one line for your preferred agent CLI or official action (such as `codex exec "$PROMPT"`, `opencode run "$PROMPT"`, `anthropics/claude-code-action`, or `openai/codex-action`) with matching scoped tool permissions, and pass it `ACE_MODEL` as its model so signatures stay true. Add the project's CI setup steps (runtime, dependency install, env vars) after each checkout, or its checks cannot run.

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
          ACE_MODEL: claude-opus-5-6 # a different model than the ticket worker
          PR_NUMBER: ${{ github.event.pull_request.number }}
        run: |
          # Replace with your CLI or Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --model "$ACE_MODEL" --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-review on pull request #${PR_NUMBER}, fix what it allows, and comment on it."
```

> [!TIP]
> To also post a PR explainer with a code walkthrough, change the prompt to:
> `Run ace-review on pull request #${PR_NUMBER}, fix what it allows, and comment on it. Then run ace-explain to post a pull request explainer.`

### Ticket worker (`.github/workflows/ace-work-ticket.yml`)

Picks the next `ace-ready` ticket, implements it, verifies it, and opens a pull request. Uses `concurrency` so at most one worker runs at a time.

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
          ACE_MODEL: claude-sonnet-5-6
        run: |
          # Replace with your CLI or Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --model "$ACE_MODEL" --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-work-ticket."
```

### Scheduled repo audit (`.github/workflows/ace-audit.yml`)

Scans one domain per scheduled run and files up to 3 `ace-needs-human` tickets for a person to triage. Read-only on code.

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
          ACE_MODEL: claude-sonnet-5-6
          DOMAIN: ${{ inputs.domain || 'security' }}
        run: |
          # Replace with your agent CLI or GitHub Action (read-only code + gh/bash for tickets).
          claude -p --model "$ACE_MODEL" --allowedTools "Read,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*)" "Run ace-audit ${DOMAIN}."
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
          ACE_MODEL: claude-sonnet-5-6
          INPUT_TOPIC: ${{ inputs.topic }}
        run: |
          TOPICS=(naming comments tests pass-through deps)
          TOPIC="${INPUT_TOPIC:-${TOPICS[$((10#$(date +%V) % ${#TOPICS[@]}))]}}"
          # Replace with your CLI or Action; Bash(bash:*) lets it run ace/check.sh.
          claude -p --model "$ACE_MODEL" --allowedTools "Read,Edit,Write,Grep,Glob,Bash(git:*),Bash(gh:*),Bash(bash:*),Bash(mktemp:*)" "Run ace-garden ${TOPIC} and open a pull request."
```

---

## 2. Cloud agent UIs

If you use a hosted agent hooked directly into GitHub (such as Cursor Cloud Agents, Codex Cloud, Claude Code Web, or another cloud runner), paste these triggers and prompts into its automation rules:

| Job | Trigger | Prompt to paste | Notes |
|---|---|---|---|
| **PR review** | PR opened or marked ready (same-repo PRs) | `Run ace-review on the pull request this run was started for, fix what it allows, and comment on it.` | Run once per PR so review and babysit stay out of a loop. Use a different model than the author model. |
| **PR babysit** | PR CI failed, review posted, or a comment that starts with `Ace` | `Run ace-babysit-pr on the pull request this run was started for.` | Fixes CI, merges conflicts, answers comments, and stops when a person must decide. |
| **Ticket worker** | Schedule or `ace-ready` label | `Run ace-work-ticket.` | Limit concurrency to 1 run at a time. Add `Open the pull request as a draft.` if you prefer drafts. |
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

## Scheduled Ace updates

Choose **Ace updates** in `/ace-setup cycle`. The [GitHub Actions starter](../skills/ace-setup/templates/RUNNER_RECIPES.md#scheduled-ace-updates-githubworkflowsace-updateyml) checks weekly, skips open update PRs, runs safe repairs and any configured check script, then opens a draft with the remaining diagnostics. Match the install flags to your project and enable PR creation for GitHub Actions. Check failures stop the job. Review the diff and run `/ace-setup` for project-specific Markdown changes before merging.

### Scheduled Ace updates (`.github/workflows/ace-update.yml`)

Match the install flags to the project's agents and selected skills. This example assumes all Ace skills under `.agents/skills`. Use a disposable runner. Review the draft before merging.

```yaml
name: Update Ace
on:
  schedule:
    - cron: "17 6 * * 1"
  workflow_dispatch:
concurrency: ace-update
permissions:
  contents: write
  pull-requests: write
jobs:
  update:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.repository.default_branch }}
          persist-credentials: false
      - id: pending
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          count=$(gh pr list --state open --search 'in:title "Update Ace"' --json number --jq length)
          echo "count=$count" >> "$GITHUB_OUTPUT"
      - if: steps.pending.outputs.count == '0'
        run: |
          npx --yes skills add tobimey/ace --skill '*' --agent codex claude-code --yes
          changes=$(git status --porcelain)
          if [ -z "$changes" ]; then exit 0; fi
          doctor=.agents/skills/ace-setup/scripts/setup-doctor.sh
          bash "$doctor" --apply
          bash "$doctor" > "$RUNNER_TEMP/report"
          git add -A -- .agents/skills skills-lock.json
          for path in .claude/skills .claude/settings.json .codex/hooks.json .cursor/hooks.json .agents/hooks.json ace/config.json ace/check.sh; do
            if [ -e "$path" ]; then git add -- "$path"; fi
          done
          if [ -f ace/check.sh ]; then bash ace/check.sh; fi
      - if: steps.pending.outputs.count == '0'
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          if git diff --cached --quiet; then exit 0; fi
          git switch -c "ace/update-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
          git -c user.name=github-actions -c user.email=github-actions[bot]@users.noreply.github.com commit -m "Update Ace"
          gh auth setup-git
          git push -u origin HEAD
          gh pr create --draft --title "Update Ace" --body-file "$RUNNER_TEMP/report"
```

### Cloud or local scheduling

For a scheduled cloud agent or local runner, follow these steps. Use a disposable checkout of the default branch and run one job at a time. Schedule weekly or monthly. Give the job permission to push an update branch and open a PR. Keep merging manual.

1. Skip if an Ace update PR is already open. Run your project's usual noninteractive install of `tobimey/ace` with the same agents and skill selection. Check for changes including new files. Stop on installation failure or if nothing changed.
2. Start a **fresh** agent in that checkout so it loads the new skills. Use this prompt:

   > Run ace-setup with safe repairs only. Preserve project edits and hook choices. Verify the update and open one pull request titled "Update Ace" containing the installed skills, lockfile and safe setup changes. Summarize changed behavior, verification and remaining decisions. Leave conflicts untouched and use a draft for unresolved items or failed checks. Never merge.

The ordinary local compatibility check runs offline. It can detect drift against installed skills only. This scheduled job handles discovering new upstream changes.
