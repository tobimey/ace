# Multiple tickets: vertical slices

Loaded by [SKILL.md](SKILL.md) only when multiple-ticket mode is chosen.

### Explore (optional)

If you have not already explored the codebase, do so to understand current state and spot prefactors that make implementation easier: make the change easy, then make the easy change.

### Draft vertical slices

Break the work into **tracer bullet** tickets:

- Each slice cuts a narrow, complete vertical path through every layer (schema, API, UI, tests) that is demoable or verifiable on its own.
- Size each slice to fit one fresh context window and one pull request (within `pull_requests.max_added_lines`).
- Schedule prefactoring first, and declare **Blocked by** edges only where one ticket genuinely gates another.

For **wide refactors**, sequence expand, then contract: first expand (add the new form beside the old so nothing breaks), migrate call sites in blast-radius batches (each blocked by expand, keeping CI green), then contract (delete the old form, blocked by every migrate batch). When batches cannot stay green alone, use a shared integration branch and block a final integrate-and-verify ticket.

Present the breakdown as a numbered list showing each slice's **Title**, **What it delivers**, **Size**, **Risk**, and **Blocked by**. Ask whether granularity, blocking edges, and merges/splits look right, and iterate until the user approves, then return to [SKILL.md](SKILL.md) to publish.
