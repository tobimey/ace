#!/usr/bin/env bash
# Tests worktree.sh on temporary git repositories. Needs git and jq.
# Usage: tests/worktree/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-help/shared/scripts/worktree.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

repo="$tmp/repo"
mkdir -p "$repo"
git -C "$repo" init -q -b main
git -C "$repo" config user.name "Test"
git -C "$repo" config user.email "test@example.test"
printf 'v1\n' > "$repo/a.txt"
git -C "$repo" add a.txt
git -C "$repo" commit -q -m "init"
git -C "$repo" branch feature

# 1. Works in place when already on default branch with clean tree.
out=$(cd "$repo" && "$script" open --default --no-fetch)
if printf '%s' "$out" | jq -e '.temporary == false and .branch == "main" and .detached == false' >/dev/null; then
  ok "works in place on clean default branch"
else
  fail "works in place on clean default branch" "out=$out"
fi

# 2. Opens a temporary worktree when on another branch and closes it cleanly.
git -C "$repo" checkout -q feature
out=$(cd "$repo" && "$script" open --default --no-fetch)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.temporary == true and .branch == "main"' >/dev/null && [ -d "$wt_path" ]; then
  ok "opens temporary worktree when on another branch"
else
  fail "opens temporary worktree when on another branch" "out=$out"
fi

close_out=$(cd "$repo" && "$script" close "$wt_path")
if printf '%s' "$close_out" | jq -e --arg p "$wt_path" '.removed == $p' >/dev/null && [ ! -d "$wt_path" ]; then
  ok "closes temporary worktree and removes directory"
else
  fail "closes temporary worktree and removes directory" "out=$close_out"
fi

# 3. Opens a temporary detached worktree when target branch is dirty in main worktree.
git -C "$repo" checkout -q main
printf 'dirty\n' >> "$repo/a.txt"
out=$(cd "$repo" && "$script" open --branch main --no-fetch)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.temporary == true and .detached == true' >/dev/null && [ -d "$wt_path" ]; then
  ok "opens detached temporary worktree when target branch is dirty"
else
  fail "opens detached temporary worktree when target branch is dirty" "out=$out"
fi
(cd "$repo" && "$script" close "$wt_path" >/dev/null)

# 4. Opens a named branch worktree when branch is not checked out elsewhere.
out=$(cd "$repo" && "$script" open --branch feature --no-fetch)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.temporary == true and .branch == "feature" and .detached == false' >/dev/null; then
  ok "checks out target branch in temporary worktree when free"
else
  fail "checks out target branch in temporary worktree when free" "out=$out"
fi
(cd "$repo" && "$script" close "$wt_path" >/dev/null)

# 5. Refuses to close the main worktree or an unregistered directory.
set +e
(cd "$repo" && "$script" close "$repo" >/dev/null 2>&1)
rc_main=$?
other_dir="$tmp/not-a-wt"
mkdir -p "$other_dir"
(cd "$repo" && "$script" close "$other_dir" >/dev/null 2>&1)
rc_other=$?
set -e
if [ "$rc_main" -eq 2 ] && [ "$rc_other" -eq 2 ]; then
  ok "refuses to close main worktree or unregistered path"
else
  fail "refuses to close main worktree or unregistered path" "rc_main=$rc_main rc_other=$rc_other"
fi

# 6. Closes a temporary worktree when run from inside it.
out=$(cd "$repo" && "$script" open --branch feature --no-fetch)
wt_path=$(printf '%s' "$out" | jq -r .path)
set +e
close_out=$(cd "$wt_path" && "$script" close "$wt_path" 2>&1)
rc=$?
set -e
if [ "$rc" -eq 0 ] && [ ! -d "$wt_path" ] && [ -d "$repo/.git" ]; then
  ok "closes temporary worktree from inside it"
else
  fail "closes temporary worktree from inside it" "rc=$rc out=$close_out"
fi

# 7. Refuses to close the main worktree when run from inside a temporary worktree.
out=$(cd "$repo" && "$script" open --branch feature --no-fetch)
wt_path=$(printf '%s' "$out" | jq -r .path)
set +e
(cd "$wt_path" && "$script" close "$repo" >/dev/null 2>&1)
rc=$?
set -e
if [ "$rc" -eq 2 ] && [ -f "$repo/a.txt" ]; then
  ok "refuses to close main worktree from inside a temporary worktree"
else
  fail "refuses to close main worktree from inside a temporary worktree" "rc=$rc"
fi
(cd "$repo" && "$script" close "$wt_path" >/dev/null)

# Remote setup: origin has main and feat; pull/7/head is a fork's "main" with its own commit.
origin="$tmp/origin.git"
git init -q --bare "$origin"
clone="$tmp/clone"
git clone -q "$repo" "$tmp/seed" 2>/dev/null
git -C "$tmp/seed" push -q "$origin" main:main main:feat
git clone -q "$origin" "$clone"
git -C "$clone" config user.name "Test"
git -C "$clone" config user.email "test@example.test"
git -C "$tmp/seed" checkout -q -b fork
printf 'fork\n' > "$tmp/seed/fork.txt"
git -C "$tmp/seed" add fork.txt
git -C "$tmp/seed" commit -q -m "fork"
fork_sha=$(git -C "$tmp/seed" rev-parse HEAD)
git -C "$tmp/seed" push -q "$origin" fork:refs/pull/7/head
main_sha=$(git -C "$clone" rev-parse origin/main)

# 8. Never resets a local branch that has unpushed commits.
git -C "$clone" checkout -q -b feat origin/feat
printf 'local\n' > "$clone/local.txt"
git -C "$clone" add local.txt
git -C "$clone" commit -q -m "unpushed"
local_sha=$(git -C "$clone" rev-parse feat)
git -C "$clone" checkout -q main
out=$(cd "$clone" && "$script" open --branch feat)
wt_path=$(printf '%s' "$out" | jq -r .path)
if [ "$(git -C "$clone" rev-parse feat)" = "$local_sha" ] && printf '%s' "$out" | jq -e '.detached == true' >/dev/null; then
  ok "keeps unpushed local commits and detaches"
else
  fail "keeps unpushed local commits and detaches" "out=$out feat=$(git -C "$clone" rev-parse feat)"
fi
(cd "$clone" && "$script" close "$wt_path" >/dev/null)

# 9. A fork ref named like a local branch neither moves that branch nor is skipped in place.
git -C "$clone" checkout -q feat
out=$(cd "$clone" && "$script" open --branch main --fetch-ref pull/7/head)
wt_path=$(printf '%s' "$out" | jq -r .path)
if [ "$(git -C "$clone" rev-parse main)" = "$main_sha" ] && [ "$(git -C "$wt_path" rev-parse HEAD)" = "$fork_sha" ]; then
  ok "opens fork ref without moving the same-named local branch"
else
  fail "opens fork ref without moving the same-named local branch" "out=$out main=$(git -C "$clone" rev-parse main)"
fi
(cd "$clone" && "$script" close "$wt_path" >/dev/null)
git -C "$clone" checkout -q main
out=$(cd "$clone" && "$script" open --branch main --fetch-ref pull/7/head)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.temporary == true' >/dev/null && [ "$(git -C "$wt_path" rev-parse HEAD)" = "$fork_sha" ] \
  && [ "$(git -C "$clone" rev-parse main)" = "$main_sha" ]; then
  ok "opens fork ref even when on the clean same-named branch"
else
  fail "opens fork ref even when on the clean same-named branch" "out=$out"
fi
(cd "$clone" && "$script" close "$wt_path" >/dev/null)

# 10. A same-repo pull request ref gets a branch with an upstream.
git -C "$tmp/seed" push -q "$origin" fork:refs/heads/pr8 fork:refs/pull/8/head
out=$(cd "$clone" && "$script" open --branch pr8 --fetch-ref pull/8/head)
wt_path=$(printf '%s' "$out" | jq -r .path)
upstream=$(git -C "$wt_path" rev-parse --abbrev-ref '@{u}' 2>/dev/null || true)
if printf '%s' "$out" | jq -e '.detached == false' >/dev/null && [ "$upstream" = "origin/pr8" ]; then
  ok "same-repo pull request branch tracks the remote"
else
  fail "same-repo pull request branch tracks the remote" "out=$out upstream=$upstream"
fi
(cd "$clone" && "$script" close "$wt_path" >/dev/null)

# 11. Fast-forwards a local branch that is only behind the remote.
git -C "$clone" branch -f pr8 "$main_sha"
out=$(cd "$clone" && "$script" open --branch pr8)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.detached == false' >/dev/null && [ "$(git -C "$clone" rev-parse pr8)" = "$fork_sha" ]; then
  ok "fast-forwards a local branch that is behind"
else
  fail "fast-forwards a local branch that is behind" "out=$out"
fi
(cd "$clone" && "$script" close "$wt_path" >/dev/null)

# 12. archive moves an existing remote and local branch aside, and no-ops when missing.
git -C "$tmp/seed" push -q "$origin" fork:refs/heads/ace/ticket-99
git -C "$clone" branch ace/ticket-99
out=$(cd "$clone" && "$script" archive ace/ticket-99)
arch_branch=$(printf '%s' "$out" | jq -r .archive_branch)
arch_sha=$(git -C "$clone" ls-remote --heads origin "refs/heads/${arch_branch}" | awk '{print $1}')
orig_left=$(git -C "$clone" ls-remote --heads origin "refs/heads/ace/ticket-99")
local_arch=$(printf '%s' "$out" | jq -r .local_archive_branch)
noop_out=$(cd "$clone" && "$script" archive ace/ticket-99)
if printf '%s' "$out" | jq -e --arg s "$fork_sha" '.archived == true and .sha == $s' >/dev/null \
  && [ "$arch_sha" = "$fork_sha" ] && [ -z "$orig_left" ] \
  && git -C "$clone" rev-parse -q --verify "refs/heads/$local_arch" >/dev/null \
  && ! git -C "$clone" rev-parse -q --verify refs/heads/ace/ticket-99 >/dev/null \
  && printf '%s' "$noop_out" | jq -e '.archived == false' >/dev/null; then
  ok "archive verifies archive commit, moves local and remote branch, and no-ops when absent"
else
  fail "archive" "out=$out arch_sha=$arch_sha orig_left=$orig_left noop=$noop_out"
fi

# Unpushed commits on the default branch stay out of a clean checkout of it.
git init -q --bare -b main "$tmp/ahead.git"
git clone -q "$tmp/ahead.git" "$tmp/ahead" 2>/dev/null
git -C "$tmp/ahead" config user.name "Test"
git -C "$tmp/ahead" config user.email "test@example.test"
git -C "$tmp/ahead" checkout -q -B main
git -C "$tmp/ahead" commit -q --allow-empty -m "base"
git -C "$tmp/ahead" push -q origin main
git -C "$tmp/ahead" commit -q --allow-empty -m "unpushed"
out=$(cd "$tmp/ahead" && "$script" open --default)
wt_path=$(printf '%s' "$out" | jq -r .path)
if printf '%s' "$out" | jq -e '.temporary == true' >/dev/null \
  && [ "$(git -C "$wt_path" rev-parse HEAD)" = "$(git -C "$tmp/ahead" rev-parse origin/main)" ]; then
  ok "leaves unpushed default-branch commits out"
else
  fail "leaves unpushed default-branch commits out" "out=$out"
fi
(cd "$tmp/ahead" && "$script" close "$wt_path" >/dev/null)

exit "$failed"
