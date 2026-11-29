#!/usr/bin/env bash
# Tests issue-write.sh validation, safe title handling, and dry-run commands.
# Usage: tests/issue-write/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-mode/shared/github/issue-write.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
pass() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

printf '### Goal\n\nFix bug.\n' > "$tmp/body.md"
printf 'Fix $(touch %s/pwned) and `uname`\n' "$tmp" > "$tmp/title.txt"

# 1. open with shell metacharacters in --title-file never executes them
out=$(bash "$script" open --repo octo/repo --title-file "$tmp/title.txt" --body-file "$tmp/body.md" --type Bug --risk high --assignee tobimey --dry-run)
if [ -e "$tmp/pwned" ]; then
  fail "title shell safety" "command substitution executed!"
elif printf '%s' "$out" | grep -q 'gh issue create --repo octo/repo --title' && printf '%s' "$out" | grep -q -- '--label risk:high' && printf '%s' "$out" | grep -q -- '--add-assignee tobimey'; then
  pass "open safely handles metacharacters, risk:high, and --assignee"
else
  fail "open dry-run" "unexpected output: $out"
fi

# 2. open with --ready sets ace:ready instead of ace:needs-human
out=$(bash "$script" open --repo octo/repo --title "Add feature" --body-file "$tmp/body.md" --type Feature --ready --dry-run)
if printf '%s' "$out" | grep -q -- '--label ace:ready' && ! printf '%s' "$out" | grep -q -- '--label ace:needs-human'; then
  pass "open --ready sets ace:ready"
else
  fail "open --ready" "unexpected output: $out"
fi

# 3. invalid type rejected
if bash "$script" open --repo octo/repo --title "Bad" --body-file "$tmp/body.md" --type Invalid --dry-run >/dev/null 2>&1; then
  fail "invalid type rejection" "accepted invalid type"
else
  pass "invalid type rejected"
fi

# 4. state swap dry-run and invalid label rejection
out=$(bash "$script" state 42 --repo octo/repo --from ace:ready --to ace:working --dry-run)
if printf '%s' "$out" | grep -q -- 'gh issue edit 42 --repo octo/repo --remove-label ace:ready --add-label ace:working'; then
  pass "state swap dry-run works"
else
  fail "state swap" "unexpected output: $out"
fi

if bash "$script" state 42 --repo octo/repo --from 'bad label!' --to ace:working --dry-run >/dev/null 2>&1; then
  fail "invalid label rejection" "accepted bad label"
else
  pass "invalid label rejected"
fi

# 5. sub-issue and block validate numeric IDs
out=$(bash "$script" sub-issue 10 11 --repo octo/repo --dry-run)
if printf '%s' "$out" | grep -q '/repos/octo/repo/issues/10/sub_issues'; then
  pass "sub-issue dry-run works"
else
  fail "sub-issue" "unexpected output: $out"
fi

out=$(bash "$script" block 11 10 --repo octo/repo --dry-run)
if printf '%s' "$out" | grep -q '/repos/octo/repo/issues/11/dependencies/blocked_by'; then
  pass "block dry-run works"
else
  fail "block" "unexpected output: $out"
fi

if bash "$script" block 11 notanumber --repo octo/repo --dry-run >/dev/null 2>&1; then
  fail "non-numeric blocker rejection" "accepted non-numeric blocker"
else
  pass "non-numeric blocker rejected"
fi

# 6. @me assignee accepted
out=$(bash "$script" open --repo octo/repo --title "Assign me" --body-file "$tmp/body.md" --type Chore --assignee @me --dry-run)
if printf '%s' "$out" | grep -q -- '--add-assignee @me'; then
  pass "open accepts --assignee @me"
else
  fail "open --assignee @me" "unexpected output: $out"
fi

# 7. empty title-file and whitespace-only title rejected
: > "$tmp/empty-title.txt"
if bash "$script" open --repo octo/repo --title-file "$tmp/empty-title.txt" --body-file "$tmp/body.md" --type Bug --dry-run >/dev/null 2>&1; then
  fail "empty title-file rejection" "accepted empty title file"
else
  pass "empty title-file rejected"
fi

if bash "$script" open --repo octo/repo --title "   " --body-file "$tmp/body.md" --type Bug --dry-run >/dev/null 2>&1; then
  fail "whitespace title rejection" "accepted whitespace title"
else
  pass "whitespace title rejected"
fi

exit "$failed"
