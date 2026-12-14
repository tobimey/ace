# Testing module (`testing`)

Sets up the project's tests in two steps (pick levels, then install and verify). Install nothing before Step 2 is confirmed.

## Scan

Read manifests, test configs, CI workflows, and `ace/VERIFY.md` (plus app packages in a monorepo). Note existing or missing tools; keep tools the project already has.

| Level | Catches | JS/TS web app | Runs in |
| --- | --- | --- | --- |
| Unit & integration | Logic that breaks | Vitest | Checks |
| End to end | Broken user flows in a real browser | Playwright | Checks (`@smoke`), Deep checks (full) |
| Generated inputs (property tests) | Unforeseen edge cases (parsing, sorting, totals) | fast-check | Checks (inside unit run) |
| Test quality (mutation tests) | Tests that pass even when code breaks | Stryker (incremental) | Deep checks |

For other stacks, pick the standard tool per level (e.g. pytest, Hypothesis, mutmut) and say so. Skip end to end for libraries/CLIs.

## Step 1 of 2 · 🧪 Testing

If every level has a tool, print `✅ Your tests cover every level.` and close per [SKILL.md](SKILL.md).

- **Why:** Fast tests (`Checks`) run after every edit; slow suites and test-quality checks go in `Deep checks` so chat stays fast.
- **What I found:** one bullet per level: ✅ `<tool>` or ❌ missing, plus what it catches in everyday words with the term in brackets.
- **Question:** What should I set up?
  - **A)** Missing essentials: unit and/or end-to-end tests (if any are missing; recommended — biggest safety net) — OR missing advanced checks: property and/or mutation tests (when essentials already exist; recommended — catches edge cases and weak tests).
  - **B)** All missing levels (when essentials are missing) — OR pick specific level(s) (when essentials exist).
  - **C)** Keep what I have.

## Step 2 of 2 · ✅ Install & verify

- **Why:** Installs pinned dev dependencies and proves each new level works on a real feature.
- **Preview:** `Install` (packages and versions) · `Files` (configs, scripts, one example test per new level, `ace/VERIFY.md`).
- **Question:** Install and save? **A)** Yes, install and verify (recommended) · **B)** Adjust first.
- **On confirm:**
  1. Install pinned dev dependencies with the project's package manager; add minimal config and scripts (incremental mutation tests).
  2. Write one real test per new level against an existing feature (`@smoke` E2E flow; property test for a multi-input rule) and run each. If existing code fails a test, report the bug and keep the test strict.
  3. Add fast commands to `Checks` and slow commands to `## Deep checks` in `ace/VERIFY.md` (or package verify file) with 1-line comments (`ace/check.sh` skips Deep checks; CI or `/ace-garden mutants` runs them).
  4. Run each new command once, report each level's result, and close per [SKILL.md](SKILL.md).
