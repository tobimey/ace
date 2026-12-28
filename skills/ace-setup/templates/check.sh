#!/usr/bin/env bash
# Edit Checks in ace/VERIFY.md and package verify files. Each distinct command runs once.
# Usage: ace/check.sh [--hook claude|codex|cursor|antigravity [--start]]
#   no flag    print results and exit 1 on failure
#   --hook H   skip unchanged turns and return failures to H up to five times
#   --start    remember the tree at prompt time
# Requires bash and git, plus jq for Cursor and Antigravity. Bad input exits 2.

# Setup doctor sources this parser. Emit each command followed by its files and a blank line.
group_checks() {
  awk '
    {
      file=$0
      checks=fence=0
      buf=""
      while ((status = getline line < file) > 0) {
        if (!fence) {
          if (line ~ /^## /) checks=(line ~ /^## Checks[[:space:]]*$/)
          if (checks && line ~ /^```/) fence=1
          continue
        }
        if (line ~ /^```/) break
        if (sub(/\\$/, " ", line)) { buf=buf line; continue }
        cmd=buf line
        buf=""
        sub(/^[[:space:]]+/, "", cmd)
        if (cmd=="" || cmd ~ /^#/ || last[cmd]==file) continue
        if (!(cmd in files)) order[++n]=cmd
        files[cmd]=files[cmd] file ORS
        last[cmd]=file
      }
      if (status < 0) { print "Cannot read " file > "/dev/stderr"; exit 2 }
      close(file)
    }
    END {
      for (i=1; i<=n; i++) {
        cmd=order[i]
        print cmd
        print files[cmd]
      }
    }
  '
}
[[ "${BASH_SOURCE[0]}" == "$0" ]] || return 0

set -uo pipefail

usage() {
  sed -n '2,/^$/p' "$0" | sed '$d'
}

hook=""
start=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --hook) [ "$#" -ge 2 ] || { echo "error: missing value for --hook" >&2; exit 2; }; hook=$2; shift 2 ;;
    --start) start=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown option '$1'" >&2; usage >&2; exit 2 ;;
  esac
done
case "$hook" in
  ""|claude|codex|cursor|antigravity) ;;
  *) echo "error: unknown hook '$hook' (claude, codex, cursor, or antigravity)" >&2; exit 2 ;;
esac

# Hooks pass event JSON on stdin. Read it all so check commands cannot, and keep only the session id.
session=""
if [ -n "$hook" ]; then
  session=$(grep -oE '"(session_id|conversation_id)"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' | sed -n '1s/.*"\([^"]*\)"$/\1/p')
fi

root=$(cd "$(dirname "$0")" && git rev-parse --show-toplevel 2>/dev/null) || { echo "error: not inside a git repository" >&2; exit 2; }
cd "$root" || exit 2
state=$(git rev-parse --git-path ace-checks)
mkdir -p "$state"
max_blocks=5

# Identifies the tree: HEAD, uncommitted changes, and untracked files.
fingerprint() {
  {
    git rev-parse HEAD 2>/dev/null
    git diff HEAD --binary 2>/dev/null
    git ls-files --others --exclude-standard -z | while IFS= read -r -d '' f; do
      printf '%s %s\n' "$f" "$(git hash-object -- "$f" 2>/dev/null)"
    done
  } | git hash-object --stdin
}

resolve_base() {
  local base cand
  base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null) || base=""
  if [ -n "$base" ] && git rev-parse -q --verify "$base^{commit}" >/dev/null 2>&1; then
    printf '%s' "$base"
    return 0
  fi
  for cand in origin/main origin/master main master; do
    if git rev-parse -q --verify "$cand^{commit}" >/dev/null 2>&1; then
      printf '%s' "$cand"
      return 0
    fi
  done
  return 1
}

changed_paths() {
  git diff --name-only HEAD 2>/dev/null
  git ls-files --others --exclude-standard
  local base
  if base=$(resolve_base); then
    git diff --name-only "$base...HEAD" 2>/dev/null || git diff --name-only "$base" HEAD 2>/dev/null || true
  fi
}

# The root verify file, then each package verify file between a changed path and the root.
# In a shallow or single-branch checkout whose base ref cannot be resolved, fall back to every
# package verify file so committed package changes are not silently skipped.
verify_files() {
  if [ -f ace/VERIFY.md ]; then echo ace/VERIFY.md; fi
  if ! resolve_base >/dev/null 2>&1; then
    {
      git ls-files '*/ace/VERIFY.md' 2>/dev/null
      git ls-files --others --exclude-standard '*/ace/VERIFY.md' 2>/dev/null
    } | while IFS= read -r f; do
      if [ -f "$f" ]; then printf '%s\n' "$f"; fi
    done | sort -u
    return
  fi
  changed_paths | while IFS= read -r p; do
    d=$(dirname "$p")
    while [ "$d" != "." ] && [ "$d" != "/" ]; do
      if [ -f "$d/ace/VERIFY.md" ]; then echo "$d/ace/VERIFY.md"; fi
      d=$(dirname "$d")
    done
  done | sort -u
}

passed=0
failed=0
report=""
run_checks() {
  local f cmd rc log file groups
  groups=$(verify_files | group_checks) || exit 2
  [ -n "$groups" ] || return 0
  log=$(mktemp) || exit 2
  while IFS= read -r cmd; do
    f=""
    while IFS= read -r file && [ -n "$file" ]; do
      f="${f:+$f, }$file"
    done
    bash -c "$cmd" </dev/null >"$log" 2>&1
    rc=$?
    if [ "$rc" -eq 0 ]; then
      passed=$((passed + 1))
      report+="PASS $cmd ($f)"$'\n'"$(tail -n 3 "$log" | sed 's/^/  /')"$'\n'
    else
      failed=$((failed + 1))
      report+="FAIL $cmd ($f, exit $rc)"$'\n'"$(tail -n 40 "$log" | sed 's/^/  /')"$'\n'
    fi
  done <<< "$groups"
  rm -f "$log"
}

fp=$(fingerprint)
if [ "$start" -eq 1 ]; then
  if [ -n "$session" ]; then
    find "$state" -name 'start-*' -mtime +7 -delete 2>/dev/null
    printf '%s\n' "$fp" >"$state/start-$session"
  fi
  if [ ! -f "$state/head" ]; then git rev-parse HEAD >"$state/head" 2>/dev/null; fi
  if [ "$hook" = cursor ]; then echo '{"continue":true}'; fi
  exit 0
fi
if [ "$fp" = "$(cat "$state/pass" 2>/dev/null)" ]; then
  if [ -z "$hook" ]; then echo "ace checks: passed (tree unchanged since the last passing run)"; fi
  exit 0
fi

block_fp=""
block_count=0
if [ -n "$hook" ]; then
  head=$(git rev-parse HEAD 2>/dev/null || true)
  last_head=$(cat "$state/head" 2>/dev/null || true)
  printf '%s\n' "$head" >"$state/head"
  # A clean tree on a known HEAD means the agent changed nothing this turn.
  if [ -z "$(git status --porcelain)" ] && { [ -z "$last_head" ] || [ "$head" = "$last_head" ]; }; then exit 0; fi
  # The tree is as this session's prompt found it, such as after a question about broken work in progress.
  if [ -n "$session" ] && [ "$fp" = "$(cat "$state/start-$session" 2>/dev/null)" ]; then exit 0; fi
  if [ -f "$state/block" ]; then read -r block_fp block_count <"$state/block"; fi
  # Unchanged since the last block: the agent gave up on the failures, so let it finish and report them.
  if [ "$fp" = "$block_fp" ]; then exit 0; fi
fi

run_checks

if [ "$failed" -eq 0 ]; then
  if [ "$passed" -eq 0 ]; then
    if [ -z "$hook" ]; then echo "ace checks: 0 checks configured"; fi
    exit 0
  fi
  printf '%s\n' "$fp" >"$state/pass"
  rm -f "$state/block"
  if [ -z "$hook" ]; then printf 'ace checks: %d passed\n%s' "$passed" "$report"; fi
  exit 0
fi

if [ -z "$hook" ]; then
  printf 'ace checks: %d failed, %d passed\n%s' "$failed" "$passed" "$report"
  exit 1
fi

block_count=$((block_count + 1))
if [ "$block_count" -gt "$max_blocks" ]; then
  rm -f "$state/block"
  exit 0
fi
printf '%s %s\n' "$fp" "$block_count" >"$state/block"
msg="Ace checks failed ($failed failed, $passed passed). Fix the code and keep every check as strict as it is. When a failure also happens without your change, it is pre-existing: name it in your reply and finish without further edits.
$(printf '%s' "$report" | awk '/^FAIL/ { show = 1 } /^PASS/ { show = 0 } show')"
case "$hook" in
  cursor) jq -n --arg msg "$msg" '{followup_message: $msg}'; exit 0 ;;
  antigravity) jq -n --arg reason "$msg" '{decision: "continue", reason: $reason}'; exit 0 ;;
esac
printf '%s\n' "$msg" >&2
exit 2
