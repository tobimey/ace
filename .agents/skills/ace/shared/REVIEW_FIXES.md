# Review fix policy

- **Fix types:**
  - `one-correct-fix`: one edit is clearly right, and a teammate would not have to choose.
  - `several-fixes`: two or more fixes are reasonable.
  - `needs-a-person`: changes a product decision, a public contract, stored data or a migration, auth, or billing. Every `spec` and `architecture` finding is `needs-a-person`, and so is any finding from a custom auditor whose file says every finding needs a person.
- **Eligibility** against `autonomy.review_fixes` (or a level named in the request; `none` on forks or unpushable branches):
  - `none`: report or reply only; fix nothing.
  - `obvious`: fix `one-correct-fix`; report or reply on `several-fixes` and `needs-a-person`.
  - `reasonable`: fix `one-correct-fix` and `several-fixes` (with the best choice); report or reply on `needs-a-person`.
- **Control files:** leave `.github/workflows/`, `AGENTS.md`, `CLAUDE.md`, `ace/`, `.agents/`, and `.claude/` untouched; report findings or stop for a person when a check or comment points there.
