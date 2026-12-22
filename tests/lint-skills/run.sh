#!/usr/bin/env bash
# Tests lint-skills.mjs synced-block verification, --sync propagation, link rebasing, and error cases.
# Usage: tests/lint-skills/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
linter="$repo/scripts/lint-skills.mjs"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

make_fixture() {
  local dir="$1"
  mkdir -p "$dir"
  cp -R "$repo/skills" "$dir/skills"
}

# 1. Clean copy passes lint-skills.
f1="$tmp/f1"
make_fixture "$f1"
if out=$(node "$linter" --repo-root "$f1" 2>&1); then
  ok "clean fixture passes lint-skills"
else
  fail "clean fixture passes lint-skills" "$out"
fi

# 2. Drifted synced block fails check mode, and --sync repairs it.
f2="$tmp/f2"
make_fixture "$f2"
node -e '
  const fs = require("fs");
  const p = process.argv[1];
  fs.writeFileSync(p, fs.readFileSync(p, "utf8").replace("## Questions", "## Questions DRIFTED"));
' "$f2/skills/ace-plan/SKILL.md"
if out=$(node "$linter" --repo-root "$f2" 2>&1); then
  fail "drifted block fails check" "unexpectedly passed: $out"
elif printf '%s' "$out" | grep -q 'synced block "questions" drifted'; then
  ok "drifted block fails check with clear message"
else
  fail "drifted block fails check" "wrong error: $out"
fi

if out=$(node "$linter" --repo-root "$f2" --sync 2>&1) \
  && node "$linter" --repo-root "$f2" >/dev/null 2>&1; then
  ok "--sync repairs drifted block"
else
  fail "--sync repairs drifted block" "$out"
fi

# 3. Canonical edit propagates via --sync and rebases relative links per caller depth.
f3="$tmp/f3"
make_fixture "$f3"
printf '\n- **Sync test link:** See [worktree.sh](scripts/worktree.sh).\n' >> "$f3/skills/ace-help/shared/CONVENTIONS.md"
if out=$(node "$linter" --repo-root "$f3" 2>&1); then
  fail "canonical edit fails before --sync" "unexpectedly passed"
else
  ok "canonical edit fails check before --sync"
fi

if out=$(node "$linter" --repo-root "$f3" --sync 2>&1) \
  && grep -q '\[worktree.sh\](shared/scripts/worktree.sh)' "$f3/skills/ace-help/SKILL.md" \
  && grep -q '\[worktree.sh\](../ace-help/shared/scripts/worktree.sh)' "$f3/skills/ace-plan/SKILL.md" \
  && node "$linter" --repo-root "$f3" >/dev/null 2>&1; then
  ok "--sync propagates edit and rebases relative links at both depths"
else
  fail "--sync rebasing" "$out"
fi

# 4. Missing expected sync block fails check.
f4="$tmp/f4"
make_fixture "$f4"
node -e '
  const fs = require("fs");
  const p = process.argv[1];
  fs.writeFileSync(p, fs.readFileSync(p, "utf8").replace(/<!-- sync:questions -->[\s\S]*<!-- \/sync:questions -->/, ""));
' "$f4/skills/ace-setup/SKILL.md"
if out=$(node "$linter" --repo-root "$f4" 2>&1); then
  fail "missing sync block fails" "unexpectedly passed"
elif printf '%s' "$out" | grep -q 'missing expected sync block "<!-- sync:questions -->"'; then
  ok "missing expected sync block fails"
else
  fail "missing sync block fails" "wrong error: $out"
fi

# 5. Unclosed sync marker fails check.
f5="$tmp/f5"
make_fixture "$f5"
node -e '
  const fs = require("fs");
  const p = process.argv[1];
  fs.writeFileSync(p, fs.readFileSync(p, "utf8").replace("<!-- /sync:questions -->", ""));
' "$f5/skills/ace-setup/SKILL.md"
if out=$(node "$linter" --repo-root "$f5" 2>&1); then
  fail "unclosed marker fails" "unexpectedly passed"
elif printf '%s' "$out" | grep -q 'unclosed sync marker'; then
  ok "unclosed sync marker fails"
else
  fail "unclosed marker fails" "wrong error: $out"
fi

# 6. Unknown sync block id fails check.
f6="$tmp/f6"
make_fixture "$f6"
printf '\n<!-- sync:unknown -->\nhello\n<!-- /sync:unknown -->\n' >> "$f6/skills/ace-setup/SKILL.md"
if out=$(node "$linter" --repo-root "$f6" 2>&1); then
  fail "unknown sync id fails" "unexpectedly passed"
elif printf '%s' "$out" | grep -q 'unknown sync block "unknown"'; then
  ok "unknown sync block id fails"
else
  fail "unknown sync id fails" "wrong error: $out"
fi

# 7. Duplicate sync block in one file fails check.
f7="$tmp/f7"
make_fixture "$f7"
printf '\n<!-- sync:questions -->\n## Questions\n<!-- /sync:questions -->\n' >> "$f7/skills/ace-setup/SKILL.md"
if out=$(node "$linter" --repo-root "$f7" 2>&1); then
  fail "duplicate sync block fails" "unexpectedly passed"
elif printf '%s' "$out" | grep -q 'duplicate sync block "questions"'; then
  ok "duplicate sync block fails"
else
  fail "duplicate sync block fails" "wrong error: $out"
fi

# 8. Direct link to inline-synced source (CONVENTIONS.md / QUESTIONS.md) fails check.
f8="$tmp/f8"
make_fixture "$f8"
printf '\nSee [QUESTIONS.md](../ace-help/shared/QUESTIONS.md).\n' >> "$f8/skills/ace-verify/SKILL.md"
if out=$(node "$linter" --repo-root "$f8" 2>&1); then
  fail "forbidden link fails" "unexpectedly passed"
elif printf '%s' "$out" | grep -q 'links to inline-synced source'; then
  ok "direct link to inline-synced source fails"
else
  fail "forbidden link fails" "wrong error: $out"
fi

if [ "$failed" -ne 0 ]; then
  exit 1
fi
