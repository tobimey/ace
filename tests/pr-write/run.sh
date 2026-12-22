#!/usr/bin/env bash
# Tests pr-write.sh validation, dry-run commands, and marker block updates.
# Usage: tests/pr-write/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-help/shared/github/pr-write.sh"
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

# 12. open dry-run includes ace-created, extra labels, and --draft
out=$(bash "$script" open --repo octo/repo --title "feat: add cache" --body-file "$tmp/comment.md" --label backend --draft --dry-run)
if printf '%s' "$out" | grep -q 'gh label create ace-created --repo octo/repo' \
  && printf '%s' "$out" | grep -q -- '--label ace-created --label backend --draft'; then
  pass "open dry-run ensures labels and passes --draft"
else
  fail "open dry-run --draft" "unexpected output: $out"
fi

# 13. open reads pull_requests.draft from repo-root ace/config.json even from a subdirectory, and --ready overrides it
mkdir -p "$tmp/draft-repo/ace" "$tmp/draft-repo/packages/web"
git -C "$tmp/draft-repo" init -q -b main
printf '{"pull_requests":{"draft":true}}\n' > "$tmp/draft-repo/ace/config.json"
out_default=$(cd "$tmp/draft-repo/packages/web" && bash "$script" open --repo octo/repo --title "feat: x" --body-file "$tmp/comment.md" --dry-run)
out_ready=$(cd "$tmp/draft-repo/packages/web" && bash "$script" open --repo octo/repo --title "feat: x" --body-file "$tmp/comment.md" --ready --dry-run)
if printf '%s' "$out_default" | grep -q -- '--draft' && ! printf '%s' "$out_ready" | grep -q -- '--draft'; then
  pass "open honors repo-root ace/config.json pull_requests.draft from subdir and --ready override"
else
  fail "open draft config" "default=$out_default ready=$out_ready"
fi

# 14. open rejects malformed ace/config.json, empty title, and leading-dash label
mkdir -p "$tmp/bad-cfg/ace"
git -C "$tmp/bad-cfg" init -q -b main
printf '{bad json\n' > "$tmp/bad-cfg/ace/config.json"
if (cd "$tmp/bad-cfg" && bash "$script" open --repo octo/repo --title "feat: x" --body-file "$tmp/comment.md" --dry-run >/dev/null 2>&1); then
  fail "open malformed config" "accepted malformed ace/config.json"
else
  pass "open rejects malformed ace/config.json"
fi

if bash "$script" open --repo octo/repo --title "   " --body-file "$tmp/comment.md" --dry-run >/dev/null 2>&1; then
  fail "open empty title" "accepted whitespace title"
else
  pass "open rejects whitespace title"
fi

if bash "$script" open --repo octo/repo --title "feat: x" --body-file "$tmp/comment.md" --label '-bad' --dry-run >/dev/null 2>&1; then
  fail "open invalid label" "accepted leading-dash label"
else
  pass "open rejects leading-dash label"
fi

# 15. open live path with stubbed gh: paginates labels, matches exact literal names (not regex), deduplicates, supports spaces, prints PR + Branch URLs
stub_bin="$tmp/stub-bin"
mkdir -p "$stub_bin" "$tmp/live-repo"
git -C "$tmp/live-repo" init -q -b feat/cache
git -C "$tmp/live-repo" config user.name "Test"
git -C "$tmp/live-repo" config user.email "test@example.test"
printf 'x\n' > "$tmp/live-repo/a.txt"
git -C "$tmp/live-repo" add a.txt
git -C "$tmp/live-repo" commit -q -m "init"

cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
log="${GH_STUB_LOG:?}"
printf '%s\n' "$*" >> "$log"
if [ "$1" = "api" ] && [ "$2" = "--paginate" ]; then
  # Large label list (2,000+ labels across two pages) to catch pipefail+SIGPIPE on grep -q,
  # with v1x2 (must NOT match v1.2) and "good first issue" on page 2.
  printf '[{"name":"ace-created"},{"name":"v1x2"}'
  i=1
  while [ "$i" -le 2000 ]; do
    printf ',{"name":"filler-label-%04d"}' "$i"
    i=$((i + 1))
  done
  printf ']\n[{"name":"good first issue"}]\n'
  exit 0
fi
if [ "$1" = "label" ] && [ "$2" = "create" ]; then
  exit 0
fi
if [ "$1" = "pr" ] && [ "$2" = "create" ]; then
  echo "https://github.com/octo/repo/pull/99"
  exit 0
fi
echo "unexpected gh call: $*" >&2
exit 1
SH
chmod +x "$stub_bin/gh"
: > "$tmp/gh-pr.log"
out=$(cd "$tmp/live-repo" && PATH="$stub_bin:$PATH" GH_STUB_LOG="$tmp/gh-pr.log" \
  bash "$script" open --repo octo/repo --title "feat: cache" --body-file "$tmp/comment.md" \
    --label "good first issue" --label "v1.2" --label "v1.2")
created_v12=$(grep -c '^label create v1\.2 --repo octo/repo$' "$tmp/gh-pr.log" || true)
created_gfi=$(grep -c '^label create good first issue ' "$tmp/gh-pr.log" || true)
created_ace=$(grep -c '^label create ace-created ' "$tmp/gh-pr.log" || true)
want_live=$'PR: https://github.com/octo/repo/pull/99\nBranch: https://github.com/octo/repo/tree/feat/cache'
if [ "$out" = "$want_live" ] && [ "$created_v12" -eq 1 ] && [ "$created_gfi" -eq 0 ] && [ "$created_ace" -eq 0 ]; then
  pass "open live path paginates labels, avoids regex false-match, deduplicates, and formats URLs"
else
  fail "open live path" "out=$out v12=$created_v12 gfi=$created_gfi ace=$created_ace log=$(cat "$tmp/gh-pr.log")"
fi

# 16. a marked comment replaces the bot's earlier one when the token cannot read /user (gh prints the error to stdout)
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_STUB_LOG"
case "$*" in
  "api user"*) echo '{"message":"Resource not accessible by integration","status":"403"}'; exit 1 ;;
  *"/issues/12/comments --paginate") echo '[{"id":7,"user":{"login":"github-actions[bot]","type":"Bot"},"body":"<!-- ace-review:all -->"}]' ;;
esac
SH
: > "$tmp/gh-bot.log"
PATH="$stub_bin:$PATH" GH_STUB_LOG="$tmp/gh-bot.log" bash "$script" comment 12 --repo octo/repo --marker ace-review:all --body-file "$tmp/comment.md" >/dev/null
if grep -q 'PATCH repos/octo/repo/issues/comments/7' "$tmp/gh-bot.log" && ! grep -q '^pr comment' "$tmp/gh-bot.log"; then
  pass "marked comment replaces the bot's own without /user access"
else
  fail "bot marked comment" "log=$(cat "$tmp/gh-bot.log")"
fi

# 17. open propagates gh failure with non-zero exit
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
exit 1
SH
chmod +x "$stub_bin/gh"
if (cd "$tmp/live-repo" && PATH="$stub_bin:$PATH" bash "$script" open --repo octo/repo --title "feat: fail" --body-file "$tmp/comment.md" >/dev/null 2>&1); then
  fail "open gh failure" "succeeded despite failing gh"
else
  pass "open propagates gh failure"
fi

exit "$failed"
