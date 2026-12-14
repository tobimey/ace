# Standards module (`standards`)

Configures `ace/CODING_STANDARDS.md` (and optional package files in a monorepo). Read [templates/CODING_STANDARDS.md](templates/CODING_STANDARDS.md) first.

If the project already keeps standards in its own docs (pointer in `ace/CODING_STANDARDS.md` or found per [CORE.md](CORE.md)), keep them there: ask only for what they lack, offer only missing starter rules in Q3, and write answers alongside the pointer lines.

## Step 1 of 1 · 📏 Coding standards

Ask in one step card (include Q4 only in a monorepo with package `ace/` folders). Note that Ace already uses sensible starter rules without this file, and the user can reply `"save defaults"` or answer only what changes.

- **Why:** Sets judgment-call rules a linter can't check, plus who is trusted to call your code, ignored folders, and known trade-offs your team accepts.
- **Starter rules:** 1-line summary of the 5 coding rules and 3 test rules in [templates/CODING_STANDARDS.md](templates/CODING_STANDARDS.md) · **Already ignored:** generated code, vendored code, lockfiles.
- **Questions:**
  1. **Trusted callers (`Trust boundaries`)**: **A)** Treat every caller as untrusted (recommended — reviews never miss a permission check) · **B)** Trust specific callers (e.g. admins, internal services).
  2. **Ignored folders & known trade-offs (`Accepted risks`)**: **A)** Keep defaults only (recommended — add exceptions later if needed) · **B)** Add skipped paths or accepted risks.
  3. **Starter rules**: **A)** Keep all starter rules (recommended — covers common bugs without duplicating your linter) · **B)** Add or remove rules.
  4. _(Monorepo only)_ **Package rules** (`<packages>`): **A)** Root rules cover all packages (recommended — simpler to maintain) · **B)** Add rules for specific packages.

## Save

Preview and confirm if the user requested custom edits; write directly on `"save defaults"` or all **A**s.

Write `ace/CODING_STANDARDS.md` from [templates/CODING_STANDARDS.md](templates/CODING_STANDARDS.md) (adding `## Accepted risks` if given, removing rejected rules) and any `PACKAGE/ace/CODING_STANDARDS.md` from [templates/PACKAGE_CODING_STANDARDS.md](templates/PACKAGE_CODING_STANDARDS.md). Close per [SKILL.md](SKILL.md).
