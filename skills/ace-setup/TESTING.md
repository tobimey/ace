# Testing module (`testing`)

Sets up the project's tests in two steps (pick levels, then install and save). Install nothing before the user confirms Step 2.

## Scan

Read package manifests, test configs, CI workflows, and `ace/VERIFY.md` (and each app package in a monorepo). For each level, note the tool the project has or that it lacks one. Keep a tool the project already has, even when the table names another.

| Level | Catches | JS/TS web app | Runs in |
| --- | --- | --- | --- |
| Unit & integration | Logic that breaks | Vitest | Checks |
| End to end | User flows that break in a real browser | Playwright | Checks: a few `@smoke` flows. Deep checks: the full suite |
| Generated inputs (property tests) | Edge cases nobody thought of, for code with a rule over many inputs (round trips, sorting, totals) | fast-check | Checks, inside the unit run |
| Test quality (mutation tests) | Tests that pass even when the code breaks | Stryker, incremental | Deep checks |

For another stack, pick that stack's most used tool per level (such as pytest, Hypothesis, and mutmut) and say so. Skip end to end for a library or CLI.

## Step 1 of 2 · 🧪 Testing

When every level has a tool, print `✅ Your tests cover every level.` and stop.

- **Why:** Tests let you and Ace change code without breaking the app. Each level catches a different kind of break.
- **What I found:** one bullet per level: ✅ `<tool>` or ❌ missing, then what it catches in everyday words with the term in brackets.
- **Question:** What should I set up? **A)** Essentials: unit and end-to-end tests · **B)** Essentials plus advanced: generated-input tests and test-quality checks · **C)** Keep what I have. Recommend **A** while an essential is missing, else **B**.

## Step 2 of 2 · ✅ Install & save

- **Why:** Installs the picked tools and proves each one works on a real feature.
- **Summary:** **Install:** dev packages and versions · **Files:** configs, scripts, one example test per new level, `ace/VERIFY.md`
- **Question:** Install and save? **A)** Yes · **B)** Change something first
- **On confirm:**
  1. Install each tool as a pinned dev dependency with the project's package manager. Add its smallest config and a script (such as `test`, `test:e2e`, `test:mutation`), running mutation tests incrementally.
  2. Write one real test per new level against an existing feature: an end-to-end test of the main user flow tagged `@smoke`, and a property test for one function with a rule over many inputs. Run each. A test that fails because the code is wrong found a bug: report it and keep the test as strict as written.
  3. Add the fast commands to "Checks" in `ace/VERIFY.md` (or the package verify file). Add a `## Deep checks` section for slow commands, one per line with a comment on what it catches. `ace/check.sh` skips it; CI or a scheduled run (`/ace-setup cycle`) runs it, and `/ace-garden mutants` uses the mutation command.
  4. Run each new command once and end with `🎉 Testing set up!` and one line per level: what it now catches and its result.
