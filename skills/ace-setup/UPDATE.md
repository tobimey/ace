# Update existing setup

## Step 0 · Audit setup

From the project root run `bash <setup>/scripts/setup-doctor.sh` ([script](scripts/setup-doctor.sh), Bash + jq). Preview only. Compare the project directly with this installation, however many updates it skipped.

- Inspect existing root and package `ace/` files against [templates/](templates/) and custom tracker [sections](../ace-help/shared/contracts/TICKET_TRACKER.md). Respect standards pointers and built-in GitHub sections. Check missing verification steps, glossary lines, standards links, duplicates and obsolete skill references in workflows per [CORE.md](CORE.md). Leave optional modules and declined hooks absent.
- Compare the marked `## Ace` section with CORE. For legacy blocks without an end marker, identify Ace lines individually. Preserve additions, edits and surrounding text.
- Explain `config_changes` using the old settings and [schema](config.schema.json). List `duplicate_checks`, `review` keys, customized runners (`runner: review`), edited hooks and ambiguous changes separately. Keep them intact even under fast-track. Missing settings inherit defaults.

If current, say so and stop.

## Step 1 · Preview & confirm updates

Show one update card with per-file changes, effects and unresolved choices. Offer all safe repairs or selected items. For an explicit safe-repair request apply only lossless changes and report decisions without waiting.

## Step 2 · Apply & verify

1. For authorized repairs run the same script with `--apply`. It translates known settings, refreshes recognized runners and existing Ace hooks only. For partial approval apply only selected edits manually. Preserve unknown keys, conflicts and user commands.
2. Merge approved missing sections and root instructions per CORE. Add verification only if requested (Step 2, retain hook choices). Delete only explicitly approved duplicates.
3. Repeat the preview. Test changed checks per CORE Step 4. Report saved files, failures and remaining decisions.
