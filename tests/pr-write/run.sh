#!/usr/bin/env bash
# Tests pr-write.sh validation, dry-run commands, and marker block updates.
# Usage: tests/pr-write/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-mode/shared/github/pr-write.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
pass() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

printf 'Model: test-model\n\nLooks good.\n' > "$tmp/comment.md"
printf '## Merge Danger\n\n**Door:** two-way\n\n**Blast Radius:** module\n' > "$tmp/danger.md"
printf '## Merge Danger\n\n**Door:** one-way\n\n**Blast Radius:** feature\n' > "$tmp/danger2.md"

# 1. comment dry-run without marker
out=$(bash "$script" comment 12 --repo octo/repo --body-file "$tmp/comment.md" --dry-run)
if printf '%s' "$out" | grep -q 'gh pr comment 12 --repo octo/repo --body-file'; then
  pass "comment dry-run emits gh pr comment"
else
  fail "comment dry-run" "unexpected output: $out"
fi

# 2. comment dry-run with marker checks viewer login first
out=$(bash "$script" comment 12 --repo octo/repo --marker ace-review:all --body-file "$tmp/comment.md" --dry-run)
if printf '%s' "$out" | grep -q 'gh api user --jq .login' && printf '%s' "$out" | grep -q 'PATCH repos/octo/repo/issues/comments/COMMENT_ID'; then
  pass "marked comment dry-run checks viewer and PATCHes"
else
  fail "marked comment dry-run" "unexpected output: $out"
fi

# 3. invalid marker rejected (prevents jq injection)
if bash "$script" comment 12 --repo octo/repo --marker 'bad") | .id' --body-file "$tmp/comment.md" --dry-run >/dev/null 2>&1; then
  fail "invalid marker rejection" "accepted malicious marker"
else
  pass "invalid marker rejected"
fi

# 4. edit-description appends marked block when absent
printf 'Initial PR body.\n' > "$tmp/pr-body.md"
out=$(bash "$script" edit-description 12 --repo octo/repo --marker ace-merge-danger --body-file "$tmp/danger.md" --from-body "$tmp/pr-body.md" --dry-run)
want=$'Initial PR body.\n\n<!-- ace-merge-danger -->\n## Merge Danger\n\n**Door:** two-way\n\n**Blast Radius:** module\n<!-- /ace-merge-danger -->'
if [ "$out" = "$want" ]; then
  pass "edit-description appends marked block when missing"
else
  fail "edit-description append" "got: $out"
fi

# 5. edit-description replaces existing marked block and preserves surrounding text
printf 'Top text.\n\n<!-- ace-merge-danger -->\nold block\n<!-- /ace-merge-danger -->\n\nBottom text.\n' > "$tmp/pr-body-existing.md"
out=$(bash "$script" edit-description 12 --repo octo/repo --marker ace-merge-danger --body-file "$tmp/danger2.md" --from-body "$tmp/pr-body-existing.md" --dry-run)
want=$'Top text.\n\n<!-- ace-merge-danger -->\n## Merge Danger\n\n**Door:** one-way\n\n**Blast Radius:** feature\n<!-- /ace-merge-danger -->\n\nBottom text.'
if [ "$out" = "$want" ]; then
  pass "edit-description replaces existing block cleanly"
else
  fail "edit-description replace" "got: $out"
fi

# 6. reply-thread leaves thread unresolved by default
out=$(bash "$script" reply-thread PRRT_kwDOTest123 --body-file "$tmp/comment.md" --dry-run)
if printf '%s' "$out" | grep -q 'addPullRequestReviewThreadReply' && ! printf '%s' "$out" | grep -q 'resolveReviewThread'; then
  pass "reply-thread skips resolve unless --resolve is passed"
else
  fail "reply-thread default" "unexpected output: $out"
fi

# 7. reply-thread resolves only when --resolve is passed
out=$(bash "$script" reply-thread PRRT_kwDOTest123 --body-file "$tmp/comment.md" --resolve --dry-run)
if printf '%s' "$out" | grep -q 'resolveReviewThread'; then
  pass "reply-thread resolves with --resolve"
else
  fail "reply-thread --resolve" "missing resolve mutation: $out"
fi

# 8. stdin body works without touching working tree
out=$(printf 'Model: test\n\nReply text.\n' | bash "$script" reply-thread PRRT_kwDOTest123 --body-file - --dry-run)
if printf '%s' "$out" | grep -q 'addPullRequestReviewThreadReply'; then
  pass "reply-thread accepts stdin via --body-file -"
else
  fail "reply-thread stdin" "unexpected output: $out"
fi

# 9. comma-joined multi-check marker is accepted
out=$(bash "$script" comment 12 --repo octo/repo --marker ace-review:spec,standards --body-file "$tmp/comment.md" --dry-run)
if printf '%s' "$out" | grep -q 'PATCH repos/octo/repo/issues/comments/COMMENT_ID'; then
  pass "comma-joined multi-check marker accepted"
else
  fail "comma-joined marker" "unexpected output: $out"
fi

# 10. edit-description replaces existing block cleanly on CRLF PR bodies
printf 'Top text.\r\n\r\n<!-- ace-merge-danger -->\r\nold block\r\n<!-- /ace-merge-danger -->\r\n\r\nBottom text.\r\n' > "$tmp/pr-body-crlf.md"
out=$(bash "$script" edit-description 12 --repo octo/repo --marker ace-merge-danger --body-file "$tmp/danger2.md" --from-body "$tmp/pr-body-crlf.md" --dry-run)
if [ "$out" = "$want" ]; then
  pass "edit-description handles CRLF PR bodies without duplicating"
else
  fail "edit-description CRLF" "got: $out"
fi

# 11. edit-description preserves trailing text when a start marker is unclosed
printf 'Top.\n<!-- ace-merge-danger -->\nImportant notes.\n' > "$tmp/pr-body-unclosed.md"
out=$(bash "$script" edit-description 12 --repo octo/repo --marker ace-merge-danger --body-file "$tmp/danger.md" --from-body "$tmp/pr-body-unclosed.md" --dry-run)
if printf '%s' "$out" | grep -q 'Important notes\.'; then
  pass "edit-description preserves text on unclosed marker"
else
  fail "edit-description unclosed marker" "wiped trailing text: $out"
fi

exit "$failed"
