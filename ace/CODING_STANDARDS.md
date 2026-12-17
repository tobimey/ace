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
- Simplify by cutting or merging existing code before adding a new layer, flag, or wrapper. Delete dead code, commented-out code, and unused exports. Version control keeps the history.
- A comment says why, not what.

## Skills

Rules for the Ace skills in `skills/`, on top of the skill rules in `ace-optimize-factory`.

- Prefixes: `ace-audit` is the auditor job (repo-wide, one pass per domain, files tickets, changes nothing). `ace-garden` is the gardener job (one topic file per topic, one scope and one fix per run, files no ticket). `ace-review` is the review job for the current change (one auditor file per auditor). `ace-` plus a verb is a cycle or shared job. Skills without the prefix are project or vendored skills, with no Ace pipeline facts.
- An Ace skill is generic. It names no project, stack, framework, database, command, path, or trust boundary of one project. Those facts live in the project's `ace/` files, and shared defaults, conventions, and contracts live under `skills/ace/shared/` (or `skills/ace-verify/DEFAULTS.md` for verification).
- The body works for any caller (slash command, UI, parent skill, runner) and on any machine. A job skill takes its input from the caller: a pull request, a diff, a base ref, or a ticket.
- Name a document by its role (coding standards, glossary) or its `ace/` path. Name another path only when that path is the work.
- A skill that follows, loads, or runs another skill lists it in `## Requires`, before the first other section, as names only. A skill named only to mark scope needs no entry.
- Keep canonical cross-skill conventions, question formatting, and review-fix rules in `skills/ace/shared/CONVENTIONS.md`, `QUESTIONS.md`, and `REVIEW_FIXES.md`, synced inline into callers with `node scripts/lint-skills.mjs --sync`. Keep signing, runner-override, and branch rules in `skills/ace/shared/github/GITHUB_PR.md` and `GITHUB_ISSUES.md`. Write a line in an individual skill only when it differs, or when a run or sub-agent reads that skill without the shared file.
- Omit `disable-model-invocation` and `agents/openai.yaml` only on the 6 safe auto-discovered local workflows (`ace`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`). Set `disable-model-invocation: true` and `agents/openai.yaml` (`allow_implicit_invocation: false`) on every other skill.
- Add a new skill to `skills/ace/SKILL.md` (and `CONTINUE.md` if it owns a workflow state). Add a new project-file section to its template in `ace-setup` (and its contract file when shared).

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
