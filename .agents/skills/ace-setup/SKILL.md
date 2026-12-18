---
name: ace-setup
description: Guides the user step by step through setting up Ace in a project (core setup, full setup, or named modules such as tickets or standards), or updates an existing setup after an Ace update.
disable-model-invocation: true
---

# Ace Setup

Core setup enables chat workflows and checks. Explicit safe-repair requests authorize only lossless updates.

Done means every step of the chosen run finished, no `<PLACEHOLDER>` remains, and the user received the summary and next steps.

## Requires

- `ace-verify`, for its [DEFAULTS.md](../ace-verify/DEFAULTS.md)

## Rules for every turn

1. **One step at a time**: inspect the repo first, print the step card, wait for the reply, then write confirmed files and advance. Group independent questions in one card; split turns when a step depends on an answer or previews files. Write nothing before confirmation (unless fast-tracked).
2. **Card & recommendations**: start with `### <emoji> Step <X> of <Y> · <Title>` (omit `of <Y>` when total depends on an answer), a 1–2 sentence **Why**, compact findings/preview, then decisions per Questions below. Always list the recommended choice first, mark it `(recommended)`, and add a 1-line plain-English `➡️` reason why.
3. **Write for beginners**: assume the user may be new to Ace and coding agents. Use everyday words first (technical term in brackets), state what each file or choice does in practice and what happens if skipped, and keep internal Ace jargon ("adapter", "contract", "provider", skill paths, raw config keys or section names) out of chat prompts. Name only project files being written.
4. **Fast-track on request**: if asked to use defaults or skip confirmations, write the remaining drafts and print one final recap.
5. **Close with next steps**: after any run (except between modules in `full`), recap saved files (editable drafts), then list unconfigured modules from the table below with their command, 1-line purpose, and recommendation for this repo (plus `/ace-setup full` if several remain).

## Pick the run

Load only the sibling guide(s) needed:

- **No argument, not set up** (no `ace/VERIFY.md` and no `<!-- added by ace -->` `## Ace` block in the root agents file): core setup ([CORE.md](CORE.md) and [HOOKS.md](HOOKS.md)).
- **Module name(s) or `full`**: run requested modules in table order. For `full`, print a 1-line roadmap (core + modules), finish missing [CORE.md](CORE.md) steps, then run remaining modules.
- **Already set up, no argument or safe repairs requested**: update ([UPDATE.md](UPDATE.md), [CORE.md](CORE.md), and [HOOKS.md](HOOKS.md)).

| Module | Guide | Writes | Adds | When to run |
| --- | --- | --- | --- | --- |
| `standards` | [STANDARDS.md](STANDARDS.md) | `ace/CODING_STANDARDS.md` | Custom review rules, trusted callers, ignored paths | **Recommended** to enforce team rules (defaults apply without it) |
| `testing` | [TESTING.md](TESTING.md) | Test tools, examples, `ace/VERIFY.md` | Unit, E2E, property, and mutation tests | **Recommended next** if unit/E2E tests are missing |
| `tickets` | [TICKETS.md](TICKETS.md) | `ticket_tracker`, labels, or `ace/TICKET_TRACKER.md` | GitHub Issues, Linear, or Jira integration | **Optional (teams/backlogs):** plans print in chat without it |
| `settings` | [SETTINGS.md](SETTINGS.md) | `ace/config.json` | Auto-fix level, draft PRs, PR cap, 2nd-model review, ADRs | **Optional:** only to change defaults |
| `cycle` | [CYCLE.md](CYCLE.md) | `ace/CYCLE.md`, optional workflows | Automated CI, cloud-agent, or scheduled runs | **Optional (automation):** skip while starting runs in chat |

## Constraints

- Keep `AGENTS.md` and `CLAUDE.md` at repo root, and Ace config in `ace/` (move any stray root `VERIFY.md` there).
- Monorepo: packages with their own checks or app get `PACKAGE/ace/VERIFY.md` (and `PACKAGE/ace/CODING_STANDARDS.md` if needed; root rules win on conflict).
- Preserve existing file content; add only missing or confirmed parts.
- Write only files for the chosen run; leave optional files absent so defaults and [config.schema.json](config.schema.json) apply.
- Match headings in [templates/](templates/) (and [TICKET_TRACKER.md](../ace/shared/contracts/TICKET_TRACKER.md) for custom trackers). For built-in GitHub Issues ([GITHUB_ISSUES.md](../ace/shared/github/GITHUB_ISSUES.md)), write only sections that differ.
- Ask for no tokens or secrets; write workflow files only when confirmed in `cycle`. GitHub PRs work with no setup.

<!-- sync:questions -->

## Questions

Use the harness's native question tool for multiple-choice chat decisions only when it always offers a free-text answer next to the choices (keep `❓` or step emojis where supported, recommended choice first, short labels). Otherwise, and in posted tickets or PR comments, use one numbered question per decision, blank lines between parts, no fence or heading:

**❓ 1 - <question title>**

<question body>

- **A)** <choice>
- **B)** <choice>

➡️ <recommended answer>

Keep bodies to one or two short sentences, choices to one short bullet, and recommendations to one sentence. Keep commands, file drafts, and long lists out of bodies (write drafts and name paths, or show a compact list). Omit choices for open questions. Define specialist terms inline.

<!-- /sync:questions -->
