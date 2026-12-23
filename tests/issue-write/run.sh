#!/usr/bin/env bash
# Tests issue-write.sh validation, safe title handling, and dry-run commands.
# Usage: tests/issue-write/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-help/shared/github/issue-write.sh"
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
elif printf '%s' "$out" | grep -q 'gh issue create --repo octo/repo --title' && printf '%s' "$out" | grep -q -- '--label ace-risk-high' && printf '%s' "$out" | grep -q -- '--add-assignee tobimey'; then
  pass "open safely handles metacharacters, ace-risk-high, and --assignee"
else
  fail "open dry-run" "unexpected output: $out"
fi

# 2. open with --ready sets ace-ready instead of ace-needs-human
out=$(bash "$script" open --repo octo/repo --title "Add feature" --body-file "$tmp/body.md" --type Feature --ready --dry-run)
if printf '%s' "$out" | grep -q -- '--label ace-ready' && ! printf '%s' "$out" | grep -q -- '--label ace-needs-human'; then
  pass "open --ready sets ace-ready"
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
out=$(bash "$script" state 42 --repo octo/repo --from ace-ready --to ace-working --dry-run)
if printf '%s' "$out" | grep -q -- 'gh issue edit 42 --repo octo/repo --remove-label ace-ready --add-label ace-working'; then
  pass "state swap dry-run works"
else
  fail "state swap" "unexpected output: $out"
fi

if bash "$script" state 42 --repo octo/repo --from 'bad label!' --to ace-working --dry-run >/dev/null 2>&1 \
  || bash "$script" state 42 --repo octo/repo --from ace-ready --to ace:working --dry-run >/dev/null 2>&1; then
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

# 8. list-ready and list-working dry-run paginate both issues and blockers
out=$(bash "$script" list-ready --repo octo/repo --dry-run)
if printf '%s' "$out" | grep -q 'gh api --paginate /repos/octo/repo/issues' \
  && printf '%s' "$out" | grep -q 'labels=ace-ready' \
  && printf '%s' "$out" | grep -q 'gh api --paginate /repos/octo/repo/issues/NUMBER/dependencies/blocked_by'; then
  pass "list-ready dry-run paginates ready issues and blockers"
else
  fail "list-ready dry-run" "unexpected output: $out"
fi

out=$(bash "$script" list-working --repo octo/repo --dry-run)
if printf '%s' "$out" | grep -q 'gh api --paginate /repos/octo/repo/issues' \
  && printf '%s' "$out" | grep -q 'labels=ace-working'; then
  pass "list-working dry-run paginates working issues"
else
  fail "list-working dry-run" "unexpected output: $out"
fi

# 9. list-ready and list-working live paths with stubbed gh: multi-page issues, PR filtering, sorting, and multi-page blockers
stub_bin="$tmp/stub-bin"
mkdir -p "$stub_bin"
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [ "$1" = "api" ] && [ "$2" = "--paginate" ]; then
  case "$3" in
    *"labels=ace-ready"*)
      # Two pages, intentionally unsorted across pages, plus a pull_request entry to filter out.
      printf '[{"number":20,"title":"Later unblocked","created_at":"2026-01-03T00:00:00Z"},{"number":99,"title":"PR item","created_at":"2026-01-01T00:00:00Z","pull_request":{"url":"x"}}]\n'
      printf '[{"number":10,"title":"Blocked on page 2","created_at":"2026-01-01T00:00:00Z"},{"number":15,"title":"First unblocked","created_at":"2026-01-02T00:00:00Z"}]\n'
      exit 0
      ;;
    *"/issues/10/dependencies/blocked_by"*)
      # Page 1 has only closed blockers; page 2 has an open blocker.
      printf '[{"state":"closed"}]\n[{"state":"open"}]\n'
      exit 0
      ;;
    *"/issues/15/dependencies/blocked_by"*)
      printf '[{"state":"closed"}]\n'
      exit 0
      ;;
    *"/issues/20/dependencies/blocked_by"*)
      printf '[]\n'
      exit 0
      ;;
    *"labels=ace-working"*)
      printf '[{"number":31,"title":"Work B","created_at":"2026-01-02T00:00:00Z"},{"number":88,"title":"PR","created_at":"2026-01-01T00:00:00Z","pull_request":{}}]\n'
      printf '[{"number":30,"title":"Work A","created_at":"2026-01-01T00:00:00Z"}]\n'
      exit 0
      ;;
  esac
fi
echo "unexpected gh call: $*" >&2
exit 1
SH
chmod +x "$stub_bin/gh"

ready_out=$(PATH="$stub_bin:$PATH" bash "$script" list-ready --repo octo/repo)
want_ready=$'15 First unblocked\n20 Later unblocked'
if [ "$ready_out" = "$want_ready" ]; then
  pass "list-ready paginates, sorts across pages, filters PRs, and checks paginated blockers"
else
  fail "list-ready live path" "got: $ready_out"
fi

working_out=$(PATH="$stub_bin:$PATH" bash "$script" list-working --repo octo/repo)
want_working=$'30 Work A\n31 Work B'
if [ "$working_out" = "$want_working" ]; then
  pass "list-working paginates, sorts across pages, and filters PRs"
else
  fail "list-working live path" "got: $working_out"
fi

# 10. Labels the repository lacks are created before adding and not removed.
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_STUB_LOG"
case "$*" in
  *"/labels?per_page=100"*) printf '[{"name":"ace-ready"}]\n' ;;
  "issue edit"*) echo "https://github.com/octo/repo/issues/42" ;;
esac
SH
export GH_STUB_LOG="$tmp/gh-labels.log"
PATH="$stub_bin:$PATH" bash "$script" update 42 --repo octo/repo --title T --body-file "$tmp/body.md" --risk low >/dev/null
PATH="$stub_bin:$PATH" bash "$script" state 42 --repo octo/repo --from ace-ready --to ace-working >/dev/null
PATH="$stub_bin:$PATH" bash "$script" state 42 --repo octo/repo --from ace-needs-human --to ace-ready >/dev/null
if ! grep -q 'remove-label ace-risk-high' "$GH_STUB_LOG" \
  && grep -q '^label create ace-working ' "$GH_STUB_LOG" \
  && grep -q -- '--add-label ace-working --remove-label ace-ready' "$GH_STUB_LOG" \
  && ! grep -q -- '--remove-label ace-needs-human' "$GH_STUB_LOG"; then
  pass "update and state handle labels the repository lacks"
else
  fail "missing labels" "log=$(cat "$GH_STUB_LOG")"
fi

# 11. list-ready marks outside authors' tickets edited after ace-ready, or that cannot be checked; bots are trusted.
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
issue() { printf '{"number":%s,"title":"T%s","created_at":"%s","author_association":"%s","user":{"type":"%s"}}' "$@"; }
timeline() { printf '{"data":{"repository":{"issue":{"lastEditedAt":%s,"timelineItems":{"nodes":[{"__typename":"LabeledEvent","createdAt":"2026-01-02T00:00:00Z","label":{"name":"ace-ready"}}%s]}}}}}' "$1" "$2"; }
case "$*" in
  *"labels=ace-ready"*) printf '[%s,%s,%s,%s,%s]\n' "$(issue 1 1 1 CONTRIBUTOR Bot)" "$(issue 2 2 2 NONE User)" "$(issue 3 3 3 NONE User)" "$(issue 4 4 4 NONE User)" "$(issue 5 5 5 NONE User)" ;;
  *blocked_by*) echo '[]' ;;
  *"number=2 "*) timeline '"2026-01-01T00:00:00Z"' '' ;;
  *"number=3 "*) timeline '"2026-01-03T00:00:00Z"' '' ;;
  *"number=4 "*) timeline null ',{"__typename":"RenamedTitleEvent","createdAt":"2026-01-03T00:00:00Z"}' ;;
  *) exit 1 ;;
esac
SH
out=$(PATH="$stub_bin:$PATH" bash "$script" list-ready --repo octo/repo)
want=$'1 T1\n2 T2\n3 [edited after ready] T3\n4 [edited after ready] T4\n5 [edited after ready] T5'
if [ "$out" = "$want" ]; then
  pass "list-ready marks outside tickets changed after approval"
else
  fail "list-ready outside edits" "got: $out"
fi

# 12. list-ready propagates gh API failure
cat > "$stub_bin/gh" <<'SH'
#!/usr/bin/env bash
exit 1
SH
chmod +x "$stub_bin/gh"
if PATH="$stub_bin:$PATH" bash "$script" list-ready --repo octo/repo >/dev/null 2>&1; then
  fail "list-ready gh failure" "succeeded despite failing gh"
else
  pass "list-ready propagates gh failure"
fi

exit "$failed"
