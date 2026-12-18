---
name: ace-plan
description: "Use when settling what to build before changing code: picking a product direction, judging a proposed change ('should we split X?'), prototyping a quick sketch to compare options, or resolving open material decisions into a plan or tickets. Skip for trivial, fully specified edits or bare opinion questions that propose no change."
---

# Ace plan

Settle **what** to build (decisions and behavior, not a code blueprint): **which** direction, **whether** a change is worth it, and **how** to build it. Follow Conventions below. Done means the How frontier is empty, the settled plan is summarized and saved (ticket, `ace/temporary-plans/`, or chat for `S` work), and the reply names `/ace-implement` as the next step. A run also ends when the user picks no direction, finishes a prototype, or stops after a verdict.

## Requires

- `ace-to-ticket`
- `ace-setup`

## Constraints

- Start at the first open level. Prototype request ("prototype X", "try both layouts", "which is faster, A or B"): Prototype. No direction picked ("what should we build next", "where should X go"): [DIRECTION.md](DIRECTION.md) (with [PRODUCT.md template](../ace-setup/templates/PRODUCT.md) and [OPEN_TICKET.md](../ace-to-ticket/OPEN_TICKET.md)). Proposed change: Whether. Settled premise (ready ticket or caller naming open decisions): How.
- Wait for the user at the end of each level.
- Write glossary terms only at Close, per "Docs". Write ADRs to `ace/adrs/`. Write to tickets only through `ace-to-ticket`, which also sets their state.

## Prototype

For a question only running code settles (or mid-plan when a How decision turns on running code):

1. Write the question and the result that settles it in two lines.
2. Build the smallest throwaway sketch on a throwaway branch or scratch folder (no tests, review, or coding standards).
3. Run each option the same way, report what you saw and the choice it points to, and delete the sketch unless the user wants to keep it.

## Whether

Judge the proposed change with facts you gather yourself: is the problem real and how big (measure when you can), does the change solve it and at what cost, and what is the cheapest alternative. Verdict: do it, do it differently (name how), or leave it. Give "do it" whenever facts support it.

When the message asks for an opinion ("what do you think") or the verdict is not "do it", state the facts and verdict in a few lines, then ask: plan as proposed, plan the alternative, or stop? Wait. Otherwise say "do it" in one line and continue to How.

## Ticket

With no ticket tracker (`ticket_tracker` unset and no `ace/TICKET_TRACKER.md`), skip all ticket steps.

When the message names a ticket, read it and its comments per `ace/TICKET_TRACKER.md` (contract: [TICKET_TRACKER.md](../ace/shared/contracts/TICKET_TRACKER.md); built-in GitHub Issues: [GITHUB_ISSUES.md](../ace/shared/github/GITHUB_ISSUES.md)) before round 1 and ask only what remains open.

## How

Map only material decisions (behavior, UX, data shape, or public contracts) as a design tree. Pick sensible defaults for low-stakes reversible details and list them in one line; when no material decision is open, skip questions and go straight to Close.

Work the tree in rounds. Ask the entire ready frontier in one round using Questions below, then wait. When a frontier question turns on running code, run Prototype and bring its result to the question. When it needs codebase or tool facts, dispatch a sub-agent and ask the user only for decisions while keeping independent questions moving.

In the last round, include only when relevant:

- **Glossary:** new terms noted, asking whether to add them (and which are core when `ace/GLOSSARY.md` exists).
- **Ticket:** if a tracker is configured, no ticket is known, and the work is `L`/`XL`, multi-window, or waiting.

On a fast-track request ("just build it", "go with your recommendations"), take recommended answers for open decisions, list them in one line, and jump to Close.

## Close

1. Summarize each settled decision and noted glossary term, and add approved terms per "Docs".
2. When `write_adrs` is `true`, write an ADR for each decision meeting [ADR.md](ADR.md) and name it.
3. When a ticket is known or chosen, run [ace-to-ticket](../ace-to-ticket/SKILL.md) (rewrite known ticket; single-ticket mode when asked). Else for work bigger than `S` (except when asked for decisions only), write `ace/temporary-plans/<slug>.md` and ensure `ace/temporary-plans/` is in `.gitignore`.
4. **Handoff:** Return the settled decisions without starting `ace-implement`. Unless asked for decisions only, follow `ace/CYCLE.md` or end with `Next: /ace-implement <ticket or plan path>` (in a fresh session for work bigger than `S`, sub-tickets, or waiting work).

## Docs

Note resolved terms for Close. At Close, add approved terms per [GLOSSARY.md](../ace/shared/contracts/GLOSSARY.md) (proposing `ace/GLOSSARY.md` when due). A run stopping before Close writes no term. Record decisions in conversation and ADRs, not the glossary.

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

<!-- sync:conventions -->

## Conventions

- **Project files and config:** Run [project-context.sh](../ace/shared/scripts/project-context.sh) as `bash <dir>/project-context.sh [TOUCHED_PATHS...]`, from project root (`--all` repo-wide). Use merged `config`, `root_files`, `custom_auditors`, `verify_files` and `coding_standards_files`. Run all checks, nearest app/behavior checks. Root standards win. Read linked docs. Match sections in order: `ace/` file, built-in GitHub helper (`ticket_tracker: "github-issues"` for tickets; GitHub PR helper for PRs), then skill default. Name any default used once in the reply. Leave missing `ace/` files missing; offer `/ace-setup` once if `has_ace_dir` is false or `upgrade_warnings` is nonempty. Summarize warnings without editing.
- **Loading sibling skills:** Load any named skill from `../<name>/SKILL.md` (or `.agents/skills/<name>/SKILL.md` / `.claude/skills/<name>/SKILL.md`). If a required skill is missing, tell the user to reinstall Ace.
- **Chat style and summaries:** Write plainly: everyday words, short sentences, concrete actions, short bullets for three or more items, no em dashes. Name a technique by what it does, with its term in brackets, such as "a test that proves the bug can't come back (regression test)". Before multi-step work, state your plan in one plain line. Skip steps that do not apply, noting a skip only when expected. Collapse multi-step chat outputs into one short summary (what changed, passing checks in one line, plus failures, app/screenshot proof, skips, or open items) and omit empty "none" lines. Express effort in scope or ticket sizes (`S`, `M`, `L`, `XL`), omitting calendar or clock time.
- **Handoff:** When a top-level workflow finishes (`ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-garden`, `ace-audit`), follow any matching section in `ace/CYCLE.md` (`ace-fix` and `ace-garden` match Build). Otherwise end with one `Next:` line naming the next `/ace-*` command (and after `ace-plan` or `ace-audit`, name the ticket state or temporary plan path).

<!-- /sync:conventions -->
