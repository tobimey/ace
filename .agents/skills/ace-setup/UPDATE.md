# Update existing setup

Brings an existing `ace/` setup up to date after an Ace release, updating the files the project already has and adding a missing `ace/VERIFY.md` or check hooks.

## Step 0 · Audit setup

Inspect what already exists (including monorepo package `ace/` folders):

1. For each existing file in `ace/` (and `PACKAGE/ace/`), check whether every section in its template under [templates/](templates/) (or [TICKET_TRACKER.md](../ace/shared/contracts/TICKET_TRACKER.md) for custom trackers, `cycle` for `CYCLE.md`) exists. Skip sections covered by built-in `github-issues` and a pointer-only `ace/CODING_STANDARDS.md`. Note a missing `ace/VERIFY.md`, a missing or outdated `ace/check.sh` vs. [templates/check.sh](templates/check.sh), and missing or outdated hook entries vs. [HOOKS.md](HOOKS.md) (for agents already hooked, or the default agents when none are hooked).
2. Check `ace/config.json` (when present) per "Schema update" below.
3. Check the root agents file for missing Glossary lines or a missing/older `<!-- added by ace -->` `## Ace` block (vs. [CORE.md](CORE.md)).
4. Find duplicate skills and (when `ace/CODING_STANDARDS.md` is missing) existing coding standards docs, per [CORE.md](CORE.md).

If nothing is missing or outdated, print `✅ **Your Ace setup is up to date!**` (noting `"what's set up here"` shows current config anytime), list unconfigured optional modules per [SKILL.md](SKILL.md), and stop.

## Step 1 · Preview & confirm updates

Print a step card titled `🔄 **Ace Setup Update**`:

- **Why:** A newer version of Ace updated sections, settings, or the `## Ace` block. Explain briefly in plain words what changed; reassure the user their own choices stay intact.
- **Planned updates:** list each file and what will be added, updated, or removed (`ace/VERIFY.md` shown before saving; duplicate skills listed as `<skill>` → `<Ace skill>`).
- **Question:** Apply these updates? **A)** Yes, apply updates (recommended — keeps your setup aligned with the installed Ace version) · **B)** Skip specific items (tell me which).

## Step 2 · Apply & verify

On confirm:

1. Add each missing section from its template in [templates/](templates/) (or matching module guide / custom tracker tool) and fill placeholders.
2. Update `ace/config.json` per "Schema update", add missing Glossary lines, add or replace an older `## Ace` block, delete confirmed duplicate skills, and write any standards pointer, each per [CORE.md](CORE.md).
3. If `ace/VERIFY.md` is missing, run Step 2 (**Checks & Verification**) from [CORE.md](CORE.md). Otherwise write `ace/check.sh` and confirmed hook entries per [HOOKS.md](HOOKS.md).
4. If any verify file was created or gained a new section, or `ace/check.sh` was created, run Step 4 (**Test your checks**) from [CORE.md](CORE.md) for it.

End with a compact `🎉 **Ace setup updated!**` list of updated files, then list unconfigured optional modules per [SKILL.md](SKILL.md).

## Schema update

For an existing `ace/config.json`, ask no settings questions:

1. Keep every value whose key is still in [config.schema.json](config.schema.json).
2. Remove retired keys no longer in the schema and note each in the summary.
3. Leave missing settings absent so their defaults apply. Never add `ticket_tracker` here; if missing and the repo is on GitHub, highlight `/ace-setup tickets` in the closing module list.
