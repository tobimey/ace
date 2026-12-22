#!/usr/bin/env bash
# Tests diff-budget.sh on temporary git repositories. Needs git and jq.
# Usage: tests/diff-budget/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-help/shared/scripts/diff-budget.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

make_repo() {
  local dir=$1
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.name "Test"
  git -C "$dir" config user.email "test@example.test"
  printf 'initial\n' > "$dir/README.md"
  git -C "$dir" add README.md
  git -C "$dir" commit -q -m "init"
}

# 1. Counts committed, staged, unstaged, and untracked added lines within budget.
repo="$tmp/r1"
make_repo "$repo"
git -C "$repo" checkout -q -b feat
printf 'a\nb\nc\n' > "$repo/committed.txt"
git -C "$repo" add committed.txt
git -C "$repo" commit -q -m "add committed"
printf 'd\ne\n' > "$repo/staged.txt"
git -C "$repo" add staged.txt
printf 'f\n' >> "$repo/committed.txt"
printf 'g\nh\n' > "$repo/untracked.txt"

out=$("$script" --repo-root "$repo" --base main --max 20)
rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | jq -e '.added_lines == 8 and .over_budget == false and .max_added_lines == 20' >/dev/null; then
  ok "counts committed, staged, unstaged, and untracked lines"
else
  fail "counts committed, staged, unstaged, and untracked lines" "rc=$rc out=$out"
fi

# 2. Exits 1 when over budget and reports top_files descending.
set +e
out=$("$script" --repo-root "$repo" --base main --max 5)
rc=$?
set -e
if [ "$rc" -eq 1 ] && printf '%s' "$out" | jq -e '.over_budget == true and .top_files[0].path == "committed.txt" and .top_files[0].added == 4' >/dev/null; then
  ok "exits 1 when over budget and sorts top_files"
else
  fail "exits 1 when over budget and sorts top_files" "rc=$rc out=$out"
fi

# 3. Skips lockfiles, snapshots, binaries, and linguist-generated files.
repo2="$tmp/r2"
make_repo "$repo2"
printf 'gen/* linguist-generated=true\n' > "$repo2/.gitattributes"
git -C "$repo2" add .gitattributes
git -C "$repo2" commit -q -m "gitattributes"
git -C "$repo2" checkout -q -b feat
printf '1\n2\n' > "$repo2/app.ts"
printf '1\n2\n3\n4\n5\n' > "$repo2/package-lock.json"
mkdir -p "$repo2/__snapshots__" "$repo2/gen"
printf '1\n2\n3\n4\n' > "$repo2/__snapshots__/ui.test.ts.snap"
printf '1\n2\n3\n4\n' > "$repo2/gen/schema.ts"
printf '\x00\x01\x02\x03' > "$repo2/icon.bin"

out=$("$script" --repo-root "$repo2" --base main --max 10)
if printf '%s' "$out" | jq -e '.added_lines == 2 and .skipped_files == 4' >/dev/null; then
  ok "skips lockfiles, snapshots, binaries, and linguist-generated files"
else
  fail "skips lockfiles, snapshots, binaries, and linguist-generated files" "out=$out"
fi

# 4. Reads pull_requests.max_added_lines from ace/config.json and honors 0 (disabled).
mkdir -p "$repo2/ace"
printf '{"pull_requests":{"max_added_lines":1}}\n' > "$repo2/ace/config.json"
set +e
out=$("$script" --repo-root "$repo2" --base main)
rc=$?
set -e
if [ "$rc" -eq 1 ] && printf '%s' "$out" | jq -e '.max_added_lines == 1 and .over_budget == true' >/dev/null; then
  ok "reads max_added_lines from ace/config.json"
else
  fail "reads max_added_lines from ace/config.json" "rc=$rc out=$out"
fi

printf '{"pull_requests":{"max_added_lines":0}}\n' > "$repo2/ace/config.json"
out=$("$script" --repo-root "$repo2" --base main)
if printf '%s' "$out" | jq -e '.max_added_lines == 0 and .over_budget == false' >/dev/null; then
  ok "max_added_lines 0 disables the budget"
else
  fail "max_added_lines 0 disables the budget" "out=$out"
fi

# 5. Rejects invalid --max input with exit 2.
set +e
"$script" --repo-root "$repo2" --max nope >/dev/null 2>&1
rc=$?
set -e
if [ "$rc" -eq 2 ]; then
  ok "rejects non-numeric --max with exit 2"
else
  fail "rejects non-numeric --max with exit 2" "rc=$rc"
fi

# 6. Counts a renamed file under its new path: plain rename, path with spaces, and a move into a generated folder.
repo3="$tmp/r3"
make_repo "$repo3"
printf 'gen/* linguist-generated=true\n' > "$repo3/.gitattributes"
mkdir -p "$repo3/src"
seq 1 20 > "$repo3/src/plain.ts"
seq 1 20 > "$repo3/src/moved.ts"
seq 1 20 > "$repo3/src/spaced.ts"
git -C "$repo3" add .
git -C "$repo3" commit -q -m "files"
git -C "$repo3" checkout -q -b feat
mkdir -p "$repo3/gen" "$repo3/my dir"
git -C "$repo3" mv src/plain.ts src/renamed.ts
git -C "$repo3" mv src/moved.ts gen/moved.ts
git -C "$repo3" mv src/spaced.ts "my dir/spaced file.ts"
printf 'x\n' >> "$repo3/src/renamed.ts"
printf 'x\ny\n' >> "$repo3/gen/moved.ts"
printf 'x\ny\nz\n' >> "$repo3/my dir/spaced file.ts"
git -C "$repo3" commit -q -am "renames"

out=$("$script" --repo-root "$repo3" --base main --max 100)
if printf '%s' "$out" | jq -e '
  .added_lines == 4 and .skipped_files == 1
  and ([.top_files[].path] == ["my dir/spaced file.ts", "src/renamed.ts"])
' >/dev/null; then
  ok "counts renames under their new path"
else
  fail "counts renames under their new path" "out=$out"
fi

exit "$failed"
