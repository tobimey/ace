# Testing

Ace aims to give every project the tests a senior engineer would set up, without asking you to know the terms. You get the safe defaults right away. The rest switches on as your project gains the tools for it.

## What Ace always does

These need no setup and no setting:

- **A test for each behavioral change.** `ace-implement` gives each planned behavior a test at the public interface (skipping only when there is no logic to test or no test runner, and naming any skip in the summary). A missing test is a `should-fix` finding in review.
- **A test that proves the bug can't come back (regression test).** `ace-fix` writes a failing test first, then fixes the code (skipping only when no testable seam exists, and saying why).
- **A test that can fail (a hand-made mutation check).** When a new test passed the first time it ran, Ace breaks the new code once, sees the test fail, and restores it.
- **Generated-input tests (property tests) where they fit.** For code with a rule over many inputs, such as a parser round trip, sorting, or totals, Ace writes a property test when the project has a library for it, and suggests `/ace-setup testing` when it does not.

Summaries name each of these by what it does, with the term in brackets, so you learn the terms as you go.

## Levels

`/ace-setup testing` checks which levels your project has, installs what you pick, and writes one real example test per new level against an existing feature. It keeps the tools you already have.

| Level | Catches | Default for JS/TS web apps | Runs |
| --- | --- | --- | --- |
| Unit & integration | Logic that breaks | Vitest | Every change |
| End to end | User flows that break in a real browser | Playwright | A few `@smoke` flows on every change, the full suite in Deep checks |
| Generated inputs (property tests) | Edge cases nobody thought of | fast-check | Every change |
| Test quality (mutation tests) | Tests that pass even when the code breaks | Stryker, incremental | Deep checks |

Other stacks get that stack's most used tool for each level, such as pytest, Hypothesis, and mutmut for Python.

## Fast and deep checks

The `Checks` section of `ace/VERIFY.md` runs after every agent turn, so it has to stay fast. Slow checks go in an optional `Deep checks` section, which `ace/check.sh` skips. Run them in CI or on a schedule (`/ace-setup cycle`). `/ace-garden mutants <scope>` runs the mutation command on one folder and adds the smallest tests that catch what survived.
