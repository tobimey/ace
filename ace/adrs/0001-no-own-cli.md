# 0001. Ship through the skills CLI, with no Ace CLI for now

Status: Accepted
Date: 2026-11-30

## Context

Some Ace steps have exactly one correct result: pull request state, settings with their defaults, which `ace/` files apply to a path, and what an outdated setup is missing. They could be code instead of skill text. We considered building an `ace` CLI for them.

## Decision

Ace ships only through `npx skills add`. Steps that need code stay as scripts inside the skills, such as the GitHub helpers in `skills/ace/shared/github/`.

## Options

- **Skills CLI only** (chosen): one install, no version skew between a CLI and the skills, and it works in every harness that reads skills.
- **Own Ace CLI**: testable, cross-platform, no `jq`, and shorter skills. But it adds a second install and needs Node in every runner.

## Consequences

The bash scripts keep needing `bash` and `jq`. Rules that are really code stay as prose in the skills and cost context on each run. Revisit when the scripts keep growing, Windows users need Ace, or the `ace` skill grows too long. The README roadmap lists the CLI as a future idea.
