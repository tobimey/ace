#!/usr/bin/env bash
# Counts non-generated added lines against a base ref and checks pull_requests.max_added_lines.
# Usage: diff-budget.sh [--base REF] [--max N] [--repo-root DIR]
#   --base REF       base ref to compare against (default: origin/<default> or <default>)
#   --max N          override max_added_lines (default: ace/config.json, else 1000; 0 disables)
#   --repo-root DIR  repository root (default: git rev-parse --show-toplevel)
# Needs git, bash, and awk (uses jq for ace/config.json when available).
# Exit 0: within budget (or disabled). Exit 1: over budget. Exit 2: bad input or git error.
set -euo pipefail

usage() {
  sed -n '2,/^set -euo/p' "$0" | sed '$d'
}

die_usage() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

base=""
max_override=""
repo_root=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --base) [ "$#" -ge 2 ] || die_usage "missing value for --base"; base=$2; shift 2 ;;
    --max) [ "$#" -ge 2 ] || die_usage "missing value for --max"; max_override=$2; shift 2 ;;
    --repo-root) [ "$#" -ge 2 ] || die_usage "missing value for --repo-root"; repo_root=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die_usage "unknown option '$1'" ;;
  esac
done

if [ -n "$max_override" ]; then
  case "$max_override" in
    *[!0-9]*) die_usage "expected non-negative integer for --max, got '$max_override'" ;;
  esac
fi

if [ -z "$repo_root" ]; then
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die_usage "not inside a git repository"
else
  [ -d "$repo_root" ] || die_usage "repo root '$repo_root' does not exist"
  repo_root=$(cd "$repo_root" && git rev-parse --show-toplevel 2>/dev/null) || die_usage "'$repo_root' is not a git repository"
fi

cd "$repo_root"

resolve_base() {
  if [ -n "$base" ]; then
    git rev-parse -q --verify "${base}^{commit}" >/dev/null 2>&1 || die_usage "base ref '$base' not found"
    printf '%s' "$base"
    return
  fi
  local sym
  sym=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)
  if [ -n "$sym" ] && git rev-parse -q --verify "${sym}^{commit}" >/dev/null 2>&1; then
    printf '%s' "$sym"
    return
  fi
  local cand
  for cand in origin/main origin/master main master; do
    if git rev-parse -q --verify "${cand}^{commit}" >/dev/null 2>&1; then
      printf '%s' "$cand"
      return
    fi
  done
  die_usage "could not detect default base ref; pass --base REF"
}

read_max_from_config() {
  local cfg="$repo_root/ace/config.json"
  if [ ! -f "$cfg" ]; then
    printf '1000'
    return
  fi
  if command -v jq >/dev/null 2>&1; then
    local val
    val=$(jq -er '.pull_requests.max_added_lines // 1000' "$cfg" 2>/dev/null) || die_usage "invalid JSON in ace/config.json"
    case "$val" in
      ''|*[!0-9]*) die_usage "pull_requests.max_added_lines must be a non-negative integer, got '$val'" ;;
    esac
    printf '%s' "$val"
  else
    local val
    val=$(awk '
      /"max_added_lines"[[:space:]]*:/ {
        sub(/.*"max_added_lines"[[:space:]]*:[[:space:]]*/, "")
        sub(/[^0-9].*/, "")
        print
        exit
      }
    ' "$cfg")
    printf '%s' "${val:-1000}"
  fi
}

is_skipped_path() {
  local p=$1
  local base_name=${p##*/}
  case "$base_name" in
    package-lock.json|pnpm-lock.yaml|yarn.lock|bun.lock|bun.lockb|Cargo.lock|Gemfile.lock|poetry.lock|uv.lock|composer.lock|Pipfile.lock|go.sum|flake.lock|Podfile.lock|Package.resolved|mix.lock|pubspec.lock|*.lock)
      return 0
      ;;
    *.snap|*.snap.*)
      return 0
      ;;
  esac
  case "/$p" in
    */__snapshots__/*) return 0 ;;
  esac
  local attr
  attr=$(git check-attr linguist-generated -- "$p" 2>/dev/null | awk -F': ' '{print $NF}')
  case "$attr" in
    set|true) return 0 ;;
  esac
  return 1
}

json_escape() {
  printf '%s' "$1" | awk '
    BEGIN { ORS = "" }
    {
      gsub(/\\/, "\\\\")
      gsub(/"/, "\\\"")
      gsub(/\t/, "\\t")
      gsub(/\r/, "\\r")
      if (NR > 1) printf "\\n"
      printf "%s", $0
    }
  '
}

base_ref=$(resolve_base)
merge_base=$(git merge-base HEAD "$base_ref" 2>/dev/null || git rev-parse --verify "${base_ref}^{commit}")
if [ -n "$max_override" ]; then
  max_lines=$max_override
else
  max_lines=$(read_max_from_config)
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
counts_file="$tmp/counts.tsv"
: > "$counts_file"

added_total=0
skipped_count=0

# Tracked changes (committed + staged + unstaged) relative to merge_base.
# With -z a rename is "added<TAB>deleted<TAB><NUL>old<NUL>new<NUL>": count it under its new path.
while IFS=$'\t' read -r -d '' added deleted path; do
  if [ -z "${path:-}" ]; then
    IFS= read -r -d '' path || break
    IFS= read -r -d '' path || break
  fi
  if [ "$added" = "-" ]; then
    skipped_count=$((skipped_count + 1))
    continue
  fi
  if is_skipped_path "$path"; then
    skipped_count=$((skipped_count + 1))
    continue
  fi
  if [ "$added" -gt 0 ]; then
    added_total=$((added_total + added))
    printf '%s\t%s\n' "$added" "$path" >> "$counts_file"
  fi
done < <(git diff --numstat -z "$merge_base")

# Untracked, non-ignored files.
while IFS= read -r -d '' path; do
  [ -f "$path" ] || continue
  if is_skipped_path "$path"; then
    skipped_count=$((skipped_count + 1))
    continue
  fi
  # Detect binary via git diff --no-index --numstat /dev/null <path>
  num_added=$(git diff --no-index --numstat /dev/null "$path" 2>/dev/null | awk -F'\t' 'NR==1 {print $1}') || true
  if [ "$num_added" = "-" ]; then
    skipped_count=$((skipped_count + 1))
    continue
  fi
  lines=${num_added:-0}
  if [ "$lines" -gt 0 ]; then
    added_total=$((added_total + lines))
    printf '%s\t%s\n' "$lines" "$path" >> "$counts_file"
  fi
done < <(git ls-files --others --exclude-standard -z)

over_budget=false
exit_code=0
if [ "$max_lines" -gt 0 ] && [ "$added_total" -gt "$max_lines" ]; then
  over_budget=true
  exit_code=1
fi

top_json="["
first=1
while IFS=$'\t' read -r cnt p; do
  [ -n "${p:-}" ] || continue
  [ "$first" -eq 1 ] || top_json="${top_json},"
  first=0
  esc_p=$(json_escape "$p")
  top_json="${top_json}{\"path\":\"${esc_p}\",\"added\":${cnt}}"
done < <(sort -t$'\t' -k1,1nr -k2,2 "$counts_file" | head -n 10)
top_json="${top_json}]"

esc_base=$(json_escape "$base_ref")
esc_mb=$(json_escape "$merge_base")
printf '{"base":"%s","merge_base":"%s","added_lines":%d,"max_added_lines":%d,"over_budget":%s,"skipped_files":%d,"top_files":%s}\n' \
  "$esc_base" "$esc_mb" "$added_total" "$max_lines" "$over_budget" "$skipped_count" "$top_json"

exit "$exit_code"
