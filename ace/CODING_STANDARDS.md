# Coding standards

Review and audit jobs read this file in full. An earlier rule wins over a later one. A rule a linter or type checker can enforce does not belong here. Add it to the linter instead.

## Out of scope

No ace job reviews, audits, or edits these paths:

- Generated code
- Vendored code
- Lockfiles
- `.agents/`
- `.claude/`

## Trust boundaries

Parties the project trusts. Missing authorization between them is not a finding.

None.

## Accepted risks

Known risks the team accepts, one line each. Review and audit leave them out.

None.

## Dependencies

Packages whose major version only a person bumps: frameworks, compilers, and runtimes.

## Rules

- Follow the patterns the codebase already uses. A second way to do the same job needs a reason.
- Use the terms in `ace/GLOSSARY.md` for names. One name per concept.
- Validate input where it enters the system: requests, files, environment, third-party responses. Trust it after that.
- Handle an error where something can be done about it. Never swallow an error silently.
- Delete dead code, commented-out code, and unused exports. Version control keeps the history.
- A comment says why, not what.

## Skills

Rules for the Ace skills in `skills/`, on top of the skill rules in `ace-optimize-factory`.

- Prefixes: `ace-audit` is the auditor job (repo-wide, one pass per domain, files tickets, changes nothing). `ace-garden` is the gardener job (one topic file per topic, one scope and one fix per run, files no ticket). `ace-review` is the review job for the current change (one auditor file per auditor). `ace-` plus a verb is a cycle or shared job. Skills without the prefix are project or vendored skills, with no Ace pipeline facts.
- An Ace skill is generic. It names no project, stack, framework, database, command, path, or trust boundary of one project. Those facts live in the project's `ace/` files, and shared defaults and contracts live under `skills/ace-mode/shared/` (or `skills/ace-verify/DEFAULTS.md` for verification).
- The body works for any caller (slash command, UI, parent skill, route) and on any machine. A job skill takes its input from the caller: a pull request, a diff, a base ref, or a ticket.
- Name a document by its role (coding standards, glossary) or its `ace/` path. Name another path only when that path is the work.
- A skill that follows, loads, or runs another skill lists it in `## Requires`, before the first other section, as names only. A skill named only to mark scope needs no entry.
- Leave out the lookup order, monorepo package walk, signing, and runner-override rules in individual skills. `ace-mode/SKILL.md` owns them. Write a line only when the skill does something else, such as answering in the reply instead of posting.
- Set `disable-model-invocation: true` on every skill except `ace-mode`.
- Add a new skill to the matching playbook in `ace-mode`. Add a new project-file section to its template in `ace-setup` (and its contract file when shared).

## Tests

- Test behavior through the public interface, not implementation details.
- A test must be able to fail. A test that only checks a mock returns what it was told to return is tautological.
- One behavior per test. The test name says the behavior.

## Smells

Judgement calls. Fix one only when the better shape is obvious and behavior stays the same.

- A boolean argument that switches what a function does. Split it into two functions.
- More than four parameters. Pass one object.
- Deep nesting. Return early.
- A magic number or string used in more than one place. Name it.
- The same logic in three or more places. Extract it.
