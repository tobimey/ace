#!/usr/bin/env bash
# Tests the ace/check.sh template on temporary git repositories. Needs git and jq.
# Usage: tests/check-script/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
template="$here/../../skills/ace-setup/templates/check.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

# make_repo DIR CHECK_LINES: a committed repo whose ace/VERIFY.md runs CHECK_LINES under "## Checks".
make_repo() {
  local dir=$1 checks=$2
  mkdir -p "$dir/ace"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.name "Test"
  git -C "$dir" config user.email "test@example.test"
  cp "$template" "$dir/ace/check.sh"
  printf '# Verify\n\n## Checks\n\n```sh\n%s\n```\n\n## Run the app\n\n```sh\necho not-a-check\n```\n' "$checks" >"$dir/ace/VERIFY.md"
  printf 'initial\n' >"$dir/README.md"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "init"
}

# run DIR ARGS...: runs the script with empty stdin, setting rc and out (stdout and stderr).
run() {
  local dir=$1; shift
  set +e
  out=$(bash "$dir/ace/check.sh" "$@" </dev/null 2>&1)
  rc=$?
  set -e
}

# 1. Runs only the Checks block, joins continuations, skips comments, and passes.
repo="$tmp/r1"
make_repo "$repo" "# a comment
echo one >>\"$tmp/r1.log\"
echo \\
  two >>\"$tmp/r1.log\""
run "$repo"
if [ "$rc" -eq 0 ] && [ "$(cat "$tmp/r1.log")" = "$(printf 'one\ntwo')" ] && printf '%s' "$out" | grep -q '^ace checks: 2 passed'; then
  ok "runs the Checks commands and passes"
else
  fail "runs the Checks commands and passes" "rc=$rc out=$out"
fi

# 2. Skips the run on a tree that already passed, and runs again after a change.
run "$repo"
lines_cached=$(wc -l <"$tmp/r1.log" | tr -d ' ')
printf 'change\n' >>"$repo/README.md"
run "$repo"
lines_changed=$(wc -l <"$tmp/r1.log" | tr -d ' ')
if [ "$lines_cached" -eq 2 ] && [ "$lines_changed" -eq 4 ]; then
  ok "caches a passing tree"
else
  fail "caches a passing tree" "after cache=$lines_cached after change=$lines_changed"
fi

# 3. Exits 1 and names the failing command without a hook.
repo="$tmp/r3"
make_repo "$repo" "echo broken-output; exit 3"
run "$repo"
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'FAIL echo broken-output; exit 3 (ace/VERIFY.md, exit 3)' && printf '%s' "$out" | grep -q 'broken-output'; then
  ok "exits 1 and names the failing command"
else
  fail "exits 1 and names the failing command" "rc=$rc out=$out"
fi

# 4. Runs a package verify file only when the change touches that package.
repo="$tmp/r4"
make_repo "$repo" "true"
mkdir -p "$repo/pkg/ace" "$repo/other"
printf '## Checks\n\n```sh\necho pkg >>"%s"\n```\n' "$tmp/r4.log" >"$repo/pkg/ace/VERIFY.md"
git -C "$repo" add -A
git -C "$repo" commit -q -m "add package"
printf 'x\n' >"$repo/other/file.txt"
run "$repo"
untouched=$( [ -f "$tmp/r4.log" ] && echo ran || echo skipped )
printf 'x\n' >"$repo/pkg/file.txt"
run "$repo"
if [ "$untouched" = "skipped" ] && [ "$(cat "$tmp/r4.log" 2>/dev/null)" = "pkg" ]; then
  ok "runs package checks only for touched packages"
else
  fail "runs package checks only for touched packages" "untouched=$untouched log=$(cat "$tmp/r4.log" 2>/dev/null)"
fi

repo="$tmp/overlap"
make_repo "$repo" 'echo first >> order
echo shared >> order; exit 3'
mkdir -p "$repo/pkg/ace"
printf '## Checks\n```sh\necho shared >> order; exit 3\necho last >> order\n```\n' > "$repo/pkg/ace/VERIFY.md"
run "$repo"
if [ "$rc" -eq 1 ] && [ "$(cat "$repo/order")" = "$(printf 'first\nshared\nlast')" ] &&
  grep -Fq 'FAIL echo shared >> order; exit 3 (ace/VERIFY.md, pkg/ace/VERIFY.md, exit 3)' <<< "$out"; then
  ok "runs overlapping checks once in order and reports both sources"
else
  fail "overlapping checks" "$out"
fi

# 5. As a hook, skips a clean tree and passes nothing to the agent.
repo="$tmp/r5"
make_repo "$repo" "echo ran >>\"$tmp/r5.log\"; exit 1"
run "$repo" --hook claude
if [ "$rc" -eq 0 ] && [ -z "$out" ] && [ ! -f "$tmp/r5.log" ]; then
  ok "hook skips a clean tree"
else
  fail "hook skips a clean tree" "rc=$rc out=$out"
fi

# 6. As a Claude Code or Codex hook, blocks with exit 2 and stderr, then lets an unchanged tree finish.
printf 'change\n' >>"$repo/README.md"
run "$repo" --hook codex
first_rc=$rc; first_out=$out
run "$repo" --hook codex
if [ "$first_rc" -eq 2 ] && printf '%s' "$first_out" | grep -q '^Ace checks failed (1 failed, 0 passed)' && [ "$rc" -eq 0 ]; then
  ok "hook blocks with exit 2, then lets an unchanged tree finish"
else
  fail "hook blocks with exit 2, then lets an unchanged tree finish" "first rc=$first_rc out=$first_out; second rc=$rc"
fi

# 7. As an Antigravity hook, keeps the agent working with a JSON decision.
printf 'change again\n' >>"$repo/README.md"
run "$repo" --hook antigravity
if [ "$rc" -eq 0 ] && printf '%s' "$out" | jq -e '.decision == "continue" and (.reason | contains("FAIL"))' >/dev/null; then
  ok "antigravity hook returns a continue decision"
else
  fail "antigravity hook returns a continue decision" "rc=$rc out=$out"
fi

# 8. As a Cursor hook, keeps the agent working with a follow-up message.
printf 'change for cursor\n' >>"$repo/README.md"
run "$repo" --hook cursor
if [ "$rc" -eq 0 ] && printf '%s' "$out" | jq -e '.followup_message | contains("FAIL")' >/dev/null; then
  ok "cursor hook returns a follow-up message"
else
  fail "cursor hook returns a follow-up message" "rc=$rc out=$out"
fi

# 9. Lets the agent finish after five blocks in a row.
repo="$tmp/r8"
make_repo "$repo" "exit 1"
blocks=0
for i in 1 2 3 4 5 6; do
  printf '%s\n' "$i" >>"$repo/README.md"
  run "$repo" --hook claude
  if [ "$rc" -eq 2 ]; then blocks=$((blocks + 1)); fi
done
if [ "$blocks" -eq 5 ] && [ "$rc" -eq 0 ]; then
  ok "stops blocking after five blocks in a row"
else
  fail "stops blocking after five blocks in a row" "blocks=$blocks last rc=$rc"
fi

# 10. Rejects an unknown hook.
run "$repo" --hook gemini
if [ "$rc" -eq 2 ]; then
  ok "rejects an unknown hook"
else
  fail "rejects an unknown hook" "rc=$rc out=$out"
fi

# 11. Runs committed package checks on a branch even without origin/HEAD.
repo="$tmp/r11"
make_repo "$repo" "true"
mkdir -p "$repo/pkg/ace" "$repo/other/ace"
printf '## Checks\n\n```sh\necho pkg >>"%s"\n```\n' "$tmp/r11.log" >"$repo/pkg/ace/VERIFY.md"
printf '## Checks\n\n```sh\necho other >>"%s"\n```\n' "$tmp/r11.log" >"$repo/other/ace/VERIFY.md"
git -C "$repo" add -A
git -C "$repo" commit -q -m "add packages"
git -C "$repo" checkout -q -b feat
printf 'changed\n' >"$repo/pkg/work.txt"
git -C "$repo" add pkg/work.txt
git -C "$repo" commit -q -m "touch pkg"
run "$repo"
if [ "$rc" -eq 0 ] && [ "$(cat "$tmp/r11.log" 2>/dev/null)" = "pkg" ]; then
  ok "runs committed package checks without origin/HEAD"
else
  fail "runs committed package checks without origin/HEAD" "rc=$rc log=$(cat "$tmp/r11.log" 2>/dev/null) out=$out"
fi

# 12. Falls back to tracked and untracked package verify files (skipping deleted ones) when no base ref exists.
repo="$tmp/r12"
mkdir -p "$repo/pkg/ace" "$repo/deleted/ace" "$repo/ace"
git -C "$repo" init -q -b develop
git -C "$repo" config user.name "Test"
git -C "$repo" config user.email "test@example.test"
cp "$template" "$repo/ace/check.sh"
printf '## Checks\n\n```sh\necho pkg12 >>"%s"\n```\n' "$tmp/r12.log" >"$repo/pkg/ace/VERIFY.md"
printf '## Checks\n\n```sh\necho del >>"%s"\n```\n' "$tmp/r12.log" >"$repo/deleted/ace/VERIFY.md"
git -C "$repo" add -A
git -C "$repo" commit -q -m "init on develop"
rm "$repo/deleted/ace/VERIFY.md"
mkdir -p "$repo/newpkg/ace"
printf '## Checks\n\n```sh\necho newpkg12 >>"%s"\n```\n' "$tmp/r12.log" >"$repo/newpkg/ace/VERIFY.md"
run "$repo"
if [ "$rc" -eq 0 ] && [ "$(sort "$tmp/r12.log" 2>/dev/null)" = "$(printf 'newpkg12\npkg12')" ]; then
  ok "falls back to tracked and untracked package checks when base ref is unresolvable"
else
  fail "falls back to tracked and untracked package checks when base ref is unresolvable" "rc=$rc log=$(cat "$tmp/r12.log" 2>/dev/null) out=$out"
fi

# 13. Reports clearly when zero checks are configured.
repo="$tmp/r13"
make_repo "$repo" "# no checks yet"
run "$repo"
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '0 checks configured'; then
  ok "reports when zero checks are configured"
else
  fail "reports when zero checks are configured" "rc=$rc out=$out"
fi

# Session start: a turn that leaves broken work as it found it skips the checks, other sessions and later edits do not.
repo="$tmp/start"
make_repo "$repo" "exit 1"
printf 'wip\n' >>"$repo/README.md"
hook_as() { set +e; out=$(printf '{"prompt":"x \\"session_id\\":\\"fake\\"","%s":"%s"}' "$1" "$2" | bash "$repo/ace/check.sh" --hook "${@:3}" 2>&1); rc=$?; set -e; }
hook_as session_id s1 claude --start; start_rc=$rc; start_out=$out
hook_as session_id s1 claude; same_rc=$rc
hook_as session_id s2 claude; other_rc=$rc
printf 'edit\n' >>"$repo/README.md"
hook_as session_id s1 claude; edit_rc=$rc
hook_as conversation_id c1 cursor --start
if [ "$start_rc$same_rc$other_rc$edit_rc" = 0022 ] && [ -z "$start_out" ] && [ "$out" = '{"continue":true}' ]; then
  ok "a turn that changes nothing skips the checks"
else
  fail "start hook" "start=$start_rc same=$same_rc other=$other_rc edit=$edit_rc out=$start_out cursor=$out"
fi

# The first turn of a fresh clone commits broken work: the hook still runs the checks.
repo="$tmp/first"
make_repo "$repo" "test ! -f broken"
hook_as session_id s1 claude --start
touch "$repo/broken"
git -C "$repo" add -A
git -C "$repo" commit -q -m "broken"
hook_as session_id s1 claude
if [ "$rc" -eq 2 ]; then ok "checks a commit made in the first turn"; else fail "checks a commit made in the first turn" "rc=$rc out=$out"; fi

# The launcher reports missing installed skills instead of exiting 127, and blocks each session only once.
repo="$tmp/launcher"
make_repo "$repo" "true"
cp "$(dirname "$template")/runner.sh" "$repo/ace/check.sh"
missing=.agents/skills/ace-setup/templates/check.sh
run "$repo"
if [ "$rc" -eq 2 ] && [[ "$out" == *"$missing is missing"* ]]; then
  ok "launcher names the missing script on a manual run"
else
  fail "launcher manual run" "rc=$rc out=$out"
fi

hook_as session_id s1 claude --start; start_rc=$rc; start_out=$out
hook_as session_id s1 claude; first_rc=$rc; first_out=$out
hook_as session_id s1 claude; again_rc=$rc
hook_as session_id s2 codex; other_rc=$rc
if [ "$start_rc$first_rc$again_rc$other_rc" = 0202 ] && [ -z "$start_out" ] && [[ "$first_out" == *"$missing is missing"* ]]; then
  ok "launcher blocks once per session"
else
  fail "launcher blocks once per session" "start=$start_rc first=$first_rc again=$again_rc other=$other_rc out=$first_out"
fi

hook_as conversation_id c1 cursor --start; cursor_start=$out
hook_as conversation_id c1 cursor; cursor_out=$out; cursor_rc=$rc
hook_as conversation_id c1 cursor; cursor_again=$out
run "$repo" --hook antigravity; ag_out=$out; ag_rc=$rc
run "$repo" --hook antigravity
if [ "$cursor_rc$ag_rc$rc" = 000 ] && [ "$cursor_start" = '{"continue":true}' ] && [ -z "$cursor_again$out" ] \
  && jq -e '.followup_message | contains("is missing")' <<<"$cursor_out" >/dev/null \
  && jq -e '.decision == "continue" and (.reason | contains("is missing"))' <<<"$ag_out" >/dev/null; then
  ok "launcher answers Cursor and Antigravity in their format"
else
  fail "launcher JSON" "cursor=$cursor_out again=$cursor_again ag=$ag_out second=$out"
fi

mkdir -p "$repo/$(dirname "$missing")"
cp "$template" "$repo/$missing"
run "$repo"
if [ "$rc" -eq 0 ] && [[ "$out" == "ace checks: 1 passed"* ]]; then
  ok "launcher runs the restored script"
else
  fail "launcher runs the restored script" "rc=$rc out=$out"
fi

exit "$failed"
