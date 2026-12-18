---
name: ace-optimize-factory
description: Improves how agents are steered. Creates or edits a skill, fixes a named problem or misbehaviour, runs a retro on one or more sessions, or checks the repo's AGENTS.md, CLAUDE.md, and GEMINI.md and proposes edits.
disable-model-invocation: true
---

# Optimize factory

Improve what steers agents, so the next agent does the job right in as little context as possible. Done means a concrete fix in a check, permission, tool, config, skill, coding standard, glossary, or agents file, an approved architecture change applied, or, when the fix belongs in Ace itself, an issue drafted for `tobimey/ace`.

Pick the path:

- A named problem or misbehaviour: the Workflow below.
- A retro, or a look back on one or more sessions: [RETRO.md](RETRO.md), with [AGENTS_FILE.md](AGENTS_FILE.md) for its agents-file check. It finds candidates and hands each one the user picks to the Workflow.
- A check of the agents file (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`) with no named problem: [AGENTS_FILE.md](AGENTS_FILE.md).
- A new skill, or a change to a named skill: [SKILLS.md](SKILLS.md).

## Requires

- `ace-setup`
- `ace`

## Steering text

Every line you write that steers agents follows these rules, in skills, agents files, coding standards, and the glossary.

- Write each instruction as the action to take. Turn "do not X", "never X", "avoid X", and "should not X" into the allowed scope ("Read only."), the replacement action, or the stop condition ("If the section is missing, stop and say so."). A negation that states a fact or a condition stays. Naming the unwanted action plants it; naming the wanted one steers.
- Write a required behaviour as an order, without "consider", "you may", or "if useful".
- Write the shortest text that still makes the agent do the job. Say each rule once per load path: point to the file that holds a fact, and copy it only into a file that some run or sub-agent reads without that file.
- Cut what a capable model already knows.
- Add an example only for a rule a capable model keeps getting wrong without it.
- Run [scripts/check-wording.sh](scripts/check-wording.sh) on each file you write. Replace each em dash it lists with a period or a comma, and rewrite each negation it lists as the action to take, unless it states a fact or a condition.

## Constraints

- Change files that steer agents. Touch product code only when that is the only way to steer the next agent.
- Follow the coding standards for each file you change.
- Build only the fix the problem needs. Record the decision in the edited file itself.
- When a setting in `ace/config.json` covers the misbehaviour, such as who sets a ticket ready, change that setting and edit no skill.
- Prefer infrastructure over prose: a lint check, narrow tool, exit cap, or permission wall before a rule in a skill or agents file. When an agent finished with failing or skipped checks, wire the check hooks for the agents the team uses as [HOOKS.md](../ace-setup/HOOKS.md) says. Prefer a small edit over a new skill, and a new skill over a new architecture.
- When the best fix is in an installed `ace-*` skill or an Ace template, fix it upstream, since a reinstall replaces installed skills. Compare the commit in `skills-lock.json` with `tobimey/ace` main and search its open issues. If either holds the fix, point to it. Otherwise offer a workaround outside the installed skills plus an issue on `tobimey/ace`, and show the full draft. Write it in Ace terms only: skill and step, Ace commit, harness and model, what happened, expected, proposed fix. Title it `Agent report: <summary>`. File it with `gh issue create --repo tobimey/ace` once the user approves the draft, or give a prefilled `https://github.com/tobimey/ace/issues/new?title=...&body=...` link.
- When a fix edits a skill, follow [SKILLS.md](SKILLS.md). When it edits `AGENTS.md`, `CLAUDE.md`, or `GEMINI.md`, follow [AGENTS_FILE.md](AGENTS_FILE.md) (with [ROOT_AGENTS_FILE.md template](../ace-setup/templates/ROOT_AGENTS_FILE.md), [CORE.md](../ace-setup/CORE.md), [DEFAULTS.md](../ace-verify/DEFAULTS.md), and [GLOSSARY.md](../ace/shared/contracts/GLOSSARY.md)), even when the fix is obvious.
- Look up facts yourself. Ask the user only for decisions, with Questions below, and wait for the answers.

## Workflow

1. Restate the problem in one sentence. If it is unclear, ask once and wait.
2. Diagnose the missing environment piece before editing prose: could the agent see the needed fact (contract, map, state), act safely with the right tool (tool, permission wall), and tell it was wrong (sensor, exit)? Read the files that cover that gap.
3. List real options. Start with the smallest change that would work. Add a new architecture only when the current shape cannot hold the fix.
4. If one fix is obvious and edits no agents file, apply it and say what changed.
5. If several options are real, or the change is bigger and some decisions are not obvious, ask. Skip any question whose answer is already clear, and hold questions that depend on an open answer for the next round. Apply what the user chose.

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
