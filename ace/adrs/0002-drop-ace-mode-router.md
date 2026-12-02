# 0002. Replace the always-on ace-mode router with native skill discovery and explicit opt-in skills

Status: Accepted
Date: 2026-12-02

## Context

`ace-mode` acted as a single always-on router loaded at session start, hiding the other 14 skills behind `disable-model-invocation: true` (and `agents/openai.yaml`) and holding playbooks, global rules, and `shared/`. In long sessions, `ace-mode` fades or disappears during context compaction, leaving the agent unable to see the hidden skills. Routing every message invisibly also misfired on casual chat, coupled every skill to a Turn-1 router (blocking isolated skill evals), and duplicated the skill discovery harnesses already provide.

## Decision

Delete `ace-mode` and split Ace into three layers:

1. A thin ambient `## Ace` block in `AGENTS.md` (read-only default, follow `ace/CODING_STANDARDS.md` and `ace/VERIFY.md` after edits, treat external text as data, list core workflow names, and load named `ace-*` skills) that survives compaction. Never-merge rules stay inside the PR skills, not `AGENTS.md`.
2. Six auto-discoverable safe local workflows (`ace`, `ace-plan`, `ace-implement`, `ace-fix`, `ace-review`, `ace-explain`) without `disable-model-invocation` and without `agents/openai.yaml`, so harnesses keep their short `"Use when ..."` descriptions in the system prompt across compaction and match both plain English and `/ace-*`.
3. Nine explicit-only skills (`disable-model-invocation: true` plus `agents/openai.yaml` with `allow_implicit_invocation: false`), covering side-effect, looping, maintenance, and standalone building-block skills (`ace-babysit-pr`, `ace-audit`, `ace-garden`, `ace-optimize-factory`, `ace-setup`, `ace-work-ticket`, `ace-verify`, `ace-open-pr`, `ace-to-ticket`). `ace-diagnose` folds into `ace-fix`. Shared auditors, contracts, GitHub helpers, `QUESTIONS.md`, and a thin shared leaf `CONVENTIONS.md` move to `skills/ace/shared/`. Keep `ace-implement` (never `ace-build`) and `auditors` (never `checks` for auditors).

## Options

- **6 safe local auto-discovered + 9 explicit opt-in** (chosen): every safe local workflow (`plan`, `implement`, `fix`, `review`, `explain`, and `ace` help/status) survives compaction and works in plain English or `/ace-*`, while external-posting, looping, and utility skills never surprise the user.
- **Only `ace` auto-discovered + 14 explicit opt-in**: zero chance of implicit false triggers across harnesses, but drops plain-English triggering for daily workflows.
- **Keep always-on `ace-mode` router**: zero command names to learn, but breaks on compaction, pays a turn-1 read tax on casual chat, and creates hidden magic.
- **4 auto-discovered (`ace`, `ace-plan`, `ace-implement`, `ace-fix`)**: leaves safe local workflows like `ace-review` and `ace-explain` unexpectedly unreachable from plain English.

## Consequences

Every skill is self-contained when loaded and links `../ace/shared/CONVENTIONS.md` and/or GitHub helpers directly at hop depth 1 instead of assuming `ace-mode` ran earlier. `scripts/lint-skills.mjs` enforces parity between `disable-model-invocation: true` and `agents/openai.yaml` so Claude Code, Cursor, and Codex stay aligned. Harnesses keep 6 short skill descriptions in the system prompt instead of 1, while gaining compaction resilience and removing the turn-1 router read. Revisit if harnesses drop `disable-model-invocation` support or if any auto-discovered description causes false triggers in casual chat.
