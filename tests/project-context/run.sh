#!/usr/bin/env bash
# Tests project-context.sh on temporary repos. Needs jq.
# Usage: tests/project-context/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-help/shared/scripts/project-context.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

# 1. Missing ace/ folder returns has_ace_dir=false and full schema defaults.
r1="$tmp/no-ace"
mkdir -p "$r1"
out=$("$script" --repo-root "$r1")
if printf '%s' "$out" | jq -e '
  .has_ace_dir == false
  and .config.autonomy.review_fixes == "obvious"
  and .config.autonomy.ready_approved_tickets == false
  and .config.autonomy.close_rejected_tickets == false
  and .config.ticket_tracker == null
  and .config.review.require_other_model == false
  and .config.pull_requests.draft == false
  and .config.pull_requests.max_added_lines == 1000
  and .config.write_adrs == false
  and (.verify_files | length) == 0
  and (.coding_standards_files | length) == 0
' >/dev/null; then
  ok "returns defaults when ace/ is missing"
else
  fail "returns defaults when ace/ is missing" "out=$out"
fi

# 2. Merges partial ace/config.json with defaults and lists root files + custom auditors.
r2="$tmp/monorepo"
mkdir -p "$r2/ace/auditors" "$r2/apps/web/ace" "$r2/apps/web/src" "$r2/packages/core/ace"
printf '# Verify\n' > "$r2/ace/VERIFY.md"
printf '# Standards\n' > "$r2/ace/CODING_STANDARDS.md"
printf '# A11y\n' > "$r2/ace/auditors/ACCESSIBILITY.md"
printf '{"$schema":"x","autonomy":{"review_fixes":"reasonable"},"pull_requests":{"draft":true}}\n' > "$r2/ace/config.json"
printf '# Web Verify\n' > "$r2/apps/web/ace/VERIFY.md"
printf '# Web Standards\n' > "$r2/apps/web/ace/CODING_STANDARDS.md"
printf '# Core Verify\n' > "$r2/packages/core/ace/VERIFY.md"

out=$("$script" --repo-root "$r2" apps/web/src/index.ts)
if printf '%s' "$out" | jq -e '
  .has_ace_dir == true
  and .config.autonomy.review_fixes == "reasonable"
  and .config.autonomy.ready_approved_tickets == false
  and .config.pull_requests.draft == true
  and .config.pull_requests.max_added_lines == 1000
  and .custom_auditors == ["ace/auditors/ACCESSIBILITY.md"]
  and .verify_files == ["ace/VERIFY.md", "apps/web/ace/VERIFY.md"]
  and .coding_standards_files == ["ace/CODING_STANDARDS.md", "apps/web/ace/CODING_STANDARDS.md"]
' >/dev/null; then
  ok "merges partial config and walks touched monorepo paths root-to-leaf"
else
  fail "merges partial config and walks touched monorepo paths root-to-leaf" "out=$out"
fi

# 3. --all discovers every package ace/ file repo-wide.
out=$("$script" --repo-root "$r2" --all)
if printf '%s' "$out" | jq -e '
  .verify_files == ["ace/VERIFY.md", "apps/web/ace/VERIFY.md", "packages/core/ace/VERIFY.md"]
  and .coding_standards_files == ["ace/CODING_STANDARDS.md", "apps/web/ace/CODING_STANDARDS.md"]
' >/dev/null; then
  ok "--all lists every package verify and coding standards file"
else
  fail "--all lists every package verify and coding standards file" "out=$out"
fi

# 4. Malformed ace/config.json fails with exit 2.
printf '{not json\n' > "$r2/ace/config.json"
set +e
"$script" --repo-root "$r2" >/dev/null 2>&1
rc=$?
set -e
if [ "$rc" -eq 2 ]; then
  ok "malformed ace/config.json exits 2"
else
  fail "malformed ace/config.json exits 2" "rc=$rc"
fi

# 5. A touched directory path (with or without a trailing slash) includes that directory's own ace/ files.
printf '{}\n' > "$r2/ace/config.json"
dir_ok=1
for p in apps/web apps/web/ ./apps/web//; do
  out=$("$script" --repo-root "$r2" "$p")
  printf '%s' "$out" | jq -e '
    .verify_files == ["ace/VERIFY.md", "apps/web/ace/VERIFY.md"]
    and .coding_standards_files == ["ace/CODING_STANDARDS.md", "apps/web/ace/CODING_STANDARDS.md"]
  ' >/dev/null || { dir_ok=0; fail "directory path includes its own ace/ files" "path=$p out=$out"; }
done
if [ "$dir_ok" -eq 1 ]; then ok "directory path includes its own ace/ files"; fi

# 6. The built-in defaults equal the "default" values in config.schema.json.
schema="$here/../../skills/ace-setup/config.schema.json"
schema_defaults=$(jq -S '
  def defaults:
    if has("default") then .default
    elif has("properties") then (.properties | with_entries(.value |= defaults) | with_entries(select(.value != null)))
    else null end;
  defaults' "$schema")
script_defaults=$("$script" --repo-root "$r1" | jq -S '.config | with_entries(select(.value != null))')
if [ "$schema_defaults" = "$script_defaults" ]; then
  ok "defaults match config.schema.json"
else
  fail "defaults match config.schema.json" "schema=$schema_defaults script=$script_defaults"
fi

bash "$here/upgrade.sh"
exit "$failed"
