# Configuration and project files

[Back to README](../README.md)

The files in `ace/` tell Ace how your project works. Core setup (`/ace-setup`) writes `VERIFY.md`, which is enough for interactive chat and default reviews. Every other file is optional: without it, Ace uses the default listed below (or stops when a skill requires that file, such as a ticket tracker for `ace-work-ticket`), naming any default it used in one line of its reply.

The files are yours: `ace-setup` writes a first draft, and you change them as the project needs. Ace reads only a few sections, finds each by its job under any heading, and leaves the rest free.

## Project files

Every file lives under `ace/`, grouped by who edits it.

### Files you edit

Core setup writes `VERIFY.md`. Add the others with `/ace-setup standards` or `/ace-setup settings` (the **Customize chat & reviews** add-ons), or create them by hand.

| File | What it says | Setup command | Without it |
|---|---|---|---|
| `VERIFY.md` | How to prove a change works: the checks that must pass, how to start the app, and how to try each kind of change, with the fastest tool made for agents, such as Vercel's `agent-browser`, before slower ones like a browser MCP. `ace-verify` follows it, and `ace/check.sh` runs its checks. An optional `Deep checks` section holds slow checks, such as mutation tests, that `ace/check.sh` skips. | `/ace-setup` (core), `/ace-setup testing` | Runs the checks your CI runs, plus lint, test, or build scripts CI skips. Starts the app with your dev script. |
| `CODING_STANDARDS.md` | Non-lintable coding rules and review policy, which review and audit check against, plus optional sections: paths to skip, parties you trust, risks the team accepts, judgement-call smells, and packages whose major only a person bumps. Put mechanical rules in a linter or type checker instead. It can also point to standards docs you already keep, such as `docs/CODING_STANDARDS.md`; Ace then reads those. | `/ace-setup` (pointer to existing docs) or `/ace-setup standards` | The rules in [the template](../skills/ace-setup/templates/CODING_STANDARDS.md). No party is trusted, no risk is accepted, no smells are flagged. |
| `config.json` | How much agents do on their own, plus pull request and planning options. See [Settings](#settings). | `/ace-setup settings` | The defaults in the schema. |
| `auditors/` | Optional custom auditors, one file each, such as `auditors/ACCESSIBILITY.md`. Each says what to find, what to drop, and how severe a finding is. `ace-review` runs each as an auditor, `ace-audit` as a domain, and `ace-garden` as a topic. Single rules go in `CODING_STANDARDS.md`. | You, from [the template](../skills/ace-setup/templates/AUDITOR.md) | Only the built-in auditors run. |

Your own pull request rules go in your pull request template or your `AGENTS.md`.

### Check hooks

Core setup also writes `ace/check.sh` and a hook that runs it each time an agent finishes a turn with changes: `.claude/settings.json` for Claude Code (VS Code loads it too, with `chat.useClaudeHooks`), `.codex/hooks.json` for Codex (each person trusts it with `/hooks`, again after a hook changes), `.cursor/hooks.json` for Cursor, and `.agents/hooks.json` for Antigravity. You pick the agents in setup. The script runs the checks of `ace/VERIFY.md` and of each package verify file the change touches. When one fails, the agent keeps working with the failure as its next prompt, up to five times in a row. A second hook remembers the tree when you send a prompt, so a turn that changes nothing, such as a question about broken work in progress, skips the checks (not in Antigravity, which has no such event). The script remembers a passing tree, so skills that run `bash ace/check.sh` before a commit cost nothing extra. Edit the commands in `VERIFY.md` and leave the script alone: project-local `.agents/skills` installs use a launcher so runner fixes arrive with skill updates. When the installed skills are missing, such as in a new worktree of a project that gitignores them, the launcher tells the agent once per session that the checks did not run. Other installs copy the runner. Setup leaves unrecognized copies for review. An agent without a hook runs the script itself, as the `## Ace` block in `AGENTS.md` says. `/ace-optimize-factory` wires the hooks when a retro finds an agent that finished with failing checks.

### Automation files

Add these when you connect a ticket tracker or unattended runners (**Tickets & automation** add-ons). See [Tickets and automation](AUTOMATION.md) for ticket states, model attribution, and runner prompts.

| File | What it says | Setup command | Without it |
|---|---|---|---|
| `TICKET_TRACKER.md` | How to read, search, open, and update tickets in a tracker such as Linear or Jira, and how it shows the [ticket states](AUTOMATION.md#ticket-states). GitHub Issues needs no file: set `"ticket_tracker": "github-issues"`, and write a file only to override a part, such as an assignee on every ticket. | `/ace-setup tickets` | No tracker: Ace writes each ticket into the reply. |
| `CYCLE.md` | What starts runs besides a person, such as a CI job or a scheduled cloud agent, the message each run gets, and, for a runner that differs from a local run, how Ace detects it (such as an env var only it sets), how it finds its pull request or ticket, what it leaves untouched, and how it posts when `gh` there acts as a person. `/ace-setup cycle` can also scaffold optional GitHub Actions workflows or print copy-paste prompts from [Runner recipes](RECIPES.md). | `/ace-setup cycle` | A person starts every run, and each workflow ends with a `Next:` line. |

### Agent-managed state

Ace creates and updates these files on its own as you plan and work. You can read or edit them anytime, and you do not need to set them up.

<details>
<summary>Show agent-managed files in <code>ace/</code></summary>

| File | What it says | Who writes it | Without it |
|---|---|---|---|
| `PRODUCT.md` | Who the product is for, the goal "better" means right now, what it leaves alone, and the direction picked for each part. `ace-plan` ranks directions against it. | `ace-plan`, the first time you pick a direction | `ace-plan` asks for the users, goal, and non-goals. |
| `GLOSSARY.md` | Every project term with its detail, once the core glossary in `AGENTS.md` outgrows it. See [Glossary](#glossary). | `ace-plan` proposes it | The core glossary in `AGENTS.md`. |
| `adrs/` | Hard-to-reverse decisions, one ADR each. `ace-implement` and `ace-explain` read the ones covering the code they touch or explain whenever the folder exists. | `ace-plan`, when `write_adrs` is on | No ADRs. |
| `temporary-plans/` | Gitignored markdown plans for work bigger than `S` when no ticket is known or chosen, so Plan and Implement run in separate sessions. `ace-open-pr` copies the plan into the pull request description and leaves the local file in place until you delete it. | `ace-plan` | Plans stay in chat (or tickets when a tracker is configured). |

</details>

## Settings

Settings in `ace/config.json` say how much agents do on their own, plus pull request and planning options. A missing file or setting uses its default, so a new Ace version needs no change to the file. Legacy autonomy levels, `review.fixes` and `who_sets_ready` (person or planning agents) translate on read. Explicit current settings win. Run `/ace-setup` to preview repairs. Unknown or conflicting keys stay for review. The `$schema` line lets your editor check the values and explain each setting.

```json
{
  "$schema": "../.agents/skills/ace-setup/config.schema.json",
  "autonomy": {
    "review_fixes": "obvious",
    "ready_approved_tickets": false,
    "close_rejected_tickets": false
  },
  "ticket_tracker": "github-issues",
  "review": { "require_other_model": false },
  "pull_requests": { "draft": false, "max_added_lines": 1000 },
  "write_adrs": false
}
```

| Setting | Values and meaning |
|---|---|
| `autonomy.review_fixes` | `none`: reviews and PR babysitting fix nothing automatically. `obvious` (default): reviews asked to fix (such as the runner prompt `Run ace-review on pull request #12, fix what it allows, and comment on it.`) and babysitting fix issues with one clearly correct fix. A review not asked to fix stays read-only and offers these fixes. Babysitting does what a member's `Ace, ...` comment asks at any level. `reasonable`: also pick the best fix when several are reasonable. Spec and architecture findings, and fixes that change a product decision, a public contract, stored data or a migration, auth, or billing, always stay findings. |
| `autonomy.ready_approved_tickets` | `false` (default): a person sets every ticket ready. `true`: tickets from a plan you approved go ready on their own. Tickets from `ace-audit` and parked directions still wait in `needs-human`. |
| `autonomy.close_rejected_tickets` | `false` (default): a ticket `ace-work-ticket` rejects moves to `needs-human` for a person. `true`: `ace-work-ticket` closes a ticket it rejects as already done or wrong, with evidence. |
| `ticket_tracker` | `github-issues` uses the built-in GitHub Issues tracker. Leave it out for another tracker, described in `ace/TICKET_TRACKER.md`, or for none. |
| `review.require_other_model` | `true`: `ace-review` never reviews a change this model built (in this session, or named in the pull request's `Model:` line), and gives you the line to start the review on another model, such as a new session or your runner. `false` (default): it reviews on request and adds a tip to use another model. |
| `pull_requests.draft` | `false` (default): `ace-open-pr` and `ace-work-ticket` open pull requests ready for review so automated CI reviews run immediately (in GitHub Actions this needs an `ACE_GH_TOKEN`, see [Runner recipes](RECIPES.md#1-github-actions)). `true`: open pull requests as drafts by default unless the message asks otherwise. |
| `pull_requests.max_added_lines` | The most lines one pull request may add (default `1000`). Binary files, lockfiles, snapshots, and files `.gitattributes` marks `linguist-generated` do not count. `ace-to-ticket` sizes tickets to fit, `ace-implement` stops to propose a cut when it nears the limit, and `ace-open-pr` pushes nothing past it and proposes a split, unless you say to push anyway. `0` turns it off. Ace adds no CI check: to enforce the limit for every pull request, add one in your CI. |
| `write_adrs` | `true`: `ace-plan` records each hard-to-reverse decision as an ADR in `ace/adrs/`. Default `false`. |

To have Ace talk in user-facing behavior instead of files and code, say so in a line of your `AGENTS.md`.

Everything else you say in the message, such as `"review this with one agent per auditor"`, `"audit security, up to 5 tickets"`, or, for a runner, `Run ace-work-ticket. Open the pull request as a draft.`

## Monorepos

A package can have its own `ace/` folder with a `VERIFY.md`, and a `CODING_STANDARDS.md` for its own rules, such as `apps/web/ace/VERIFY.md`. `ace-setup` creates one for each package with its own checks or app. Nothing lists them: for a changed file, Ace reads the root `ace/` folder plus every `ace/` folder between that file and the root. The runner executes identical commands once in first-seen order and lists every applicable file in the result. Setup reports commands shared across files in `duplicate_checks` without changing them. Root coding standards win on conflict. The glossary, ticket tracker, and settings exist only at the root.

## Glossary

The glossary is the shared language between you and the agent. Its core is a Glossary section in your root `AGENTS.md`, one line per term, up to about 25, because harnesses load that file into every session. `ace-plan` adds terms as plans settle them. Once the core outgrows that, or one word means different things in different parts of the project, it proposes a full `ace/GLOSSARY.md` and keeps the terms you pick in the core.
