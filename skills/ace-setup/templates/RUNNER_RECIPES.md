# Runner recipes

Templates for `/ace-setup cycle`. Copy only the workflows the user picks into `.github/workflows/`, or print the Cloud Agent / Local CLI rows directly in chat. Replace the CLI line with the user's agent CLI or official GitHub Action, allowing `git`, `gh`, `bash` (Ace's helper scripts), and the project's verify checks. Add the project's CI setup steps (runtime, dependency install, env vars) after each checkout, or its checks cannot run. Allowed tools only stop the job from asking; `bash` and `git` can still run any code, so tell the user to rely on token permissions, fork-PR skipping, and a throwaway runner. Also tell them: the built-in `GITHUB_TOKEN` starts no other workflows, so a worker's pull request gets no review or CI and pushed fixes get no CI; to chain them, store a GitHub App or fine-grained token (contents, pull requests, issues: write) as the `ACE_GH_TOKEN` secret. Without it, `gh pr create` also needs "Allow GitHub Actions to create and approve pull requests" in the repository settings.

## GitHub Actions

### PR review (`.github/workflows/ace-review.yml`)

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

### Ticket worker (`.github/workflows/ace-work-ticket.yml`)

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

### Scheduled audit (`.github/workflows/ace-audit.yml`)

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

## Cloud agent UIs

For cloud or local **Ace updates**, schedule weekly in a clean checkout, concurrency one. Skip open update PRs. Repeat the project's noninteractive Ace install with unchanged selections. On success with changes, start a fresh agent: `Run ace-setup with safe repairs only, verify and open one Update Ace PR with skills, lockfile and repairs. Report unresolved choices and failures in a draft. Never merge.`

| Job | Trigger | Prompt | Rule |
| --- | --- | --- | --- |
| PR review | PR opened or marked ready (same-repo PRs) | `Run ace-review on the pull request this run was started for, fix what it allows, and comment on it.` | Run once per PR, ideally on another model. |
| PR babysit | CI failed or review comment posted | `Run ace-babysit-pr on the pull request this run was started for.` | Stops when a person must decide. |
| Ticket worker | Schedule or `ace:ready` label | `Run ace-work-ticket.` | Concurrency 1. Add `Open the pull request as a draft.` for drafts. |
| Scheduled audit | Weekly schedule | `Run ace-audit <domain>.` | Domains: `security`, `logic`, `performance`, `architecture`, `health`, or a custom auditor. |
| Scheduled garden | Weekly schedule | `Run ace-garden <topic> and open a pull request.` | Topics: `naming`, `comments`, `tests`, `mutants`, `pass-through`, `deps`, or a custom auditor. |

## Local CLI

Headless CLIs ask before shell commands. Allow `git`, `gh`, `bash` (Ace's helper scripts), and your verify checks in CLI settings or `--allowedTools`, and run in an isolated container as non-root.

- PR review: `codex exec "Run ace-review on pull request #12, fix what it allows, and comment on it."`
- PR babysit (watch): `claude -p "Run ace-babysit-pr on PR #12 in watch mode."`
- Ticket worker: `claude -p "Run ace-work-ticket."`
- Audit: `claude -p "Run ace-audit security."`
- Garden: `claude -p "Run ace-garden naming and open a pull request."`
