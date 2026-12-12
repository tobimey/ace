#!/usr/bin/env bash
# Resolves Ace project config (merged with schema defaults) and applicable ace/ files (including monorepo packages).
# Usage: project-context.sh [--repo-root DIR] [--all] [PATH...]
#   --repo-root DIR  repository root (default: git rev-parse --show-toplevel, else pwd)
#   --all            include every package ace/{VERIFY,CODING_STANDARDS}.md in the repo
#   PATH...          repo-relative touched paths to walk upward for package ace/ files
# Needs bash and jq (git optional for repo-root detection and --all).
# Exit 0 on success, 2 on bad input or malformed ace/config.json.
set -euo pipefail

usage() {
  sed -n '2,/^set -euo/p' "$0" | sed '$d'
}

die_usage() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

command -v jq >/dev/null 2>&1 || die_usage "jq is required"

repo_root=""
all_packages=0
paths=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo-root) [ "$#" -ge 2 ] || die_usage "missing value for --repo-root"; repo_root=$2; shift 2 ;;
    --all) all_packages=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; while [ "$#" -gt 0 ]; do paths+=("$1"); shift; done ;;
    -*) die_usage "unknown option '$1'" ;;
    *) paths+=("$1"); shift ;;
  esac
done

if [ -z "$repo_root" ]; then
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
else
  [ -d "$repo_root" ] || die_usage "repo root '$repo_root' does not exist"
  repo_root=$(cd "$repo_root" && pwd -P)
fi

cd "$repo_root"

has_ace_dir=false
[ -d "ace" ] && has_ace_dir=true

# Merge ace/config.json with the defaults. They are a copy of the "default" values in
# skills/ace-setup/config.schema.json: change both together (tests/project-context/run.sh compares them).
defaults='{
  "autonomy": {
    "review_fixes": "obvious",
    "ready_approved_tickets": false,
    "close_rejected_tickets": false
  },
  "ticket_tracker": null,
  "review": {
    "require_other_model": false
  },
  "pull_requests": {
    "draft": false,
    "max_added_lines": 1000
  },
  "write_adrs": false
}'

if [ -f "ace/config.json" ]; then
  config_json=$(jq -s '.[0] * (.[1] | del(."$schema"))' <(printf '%s' "$defaults") "ace/config.json" 2>/dev/null) \
    || die_usage "malformed JSON in ace/config.json"
else
  config_json=$(printf '%s' "$defaults" | jq -c .)
fi

# Collect existing root ace/ files and custom auditors.
root_files=()
for f in ace/VERIFY.md ace/CODING_STANDARDS.md ace/config.json ace/TICKET_TRACKER.md ace/CYCLE.md ace/PRODUCT.md ace/GLOSSARY.md; do
  if [ -f "$f" ]; then
    root_files+=("$f")
  fi
done

auditors=()
if [ -d "ace/auditors" ]; then
  while IFS= read -r f; do
    if [ -n "$f" ]; then
      auditors+=("$f")
    fi
  done < <(find ace/auditors -maxdepth 1 -type f -name '*.md' | sort)
fi

# Collect applicable VERIFY.md and CODING_STANDARDS.md files (root first, then package files).
verify_files=()
standards_files=()

add_verify() {
  local val=$1 existing
  for existing in "${verify_files[@]+"${verify_files[@]}"}"; do
    if [ "$existing" = "$val" ]; then return 0; fi
  done
  verify_files+=("$val")
}

add_standards() {
  local val=$1 existing
  for existing in "${standards_files[@]+"${standards_files[@]}"}"; do
    if [ "$existing" = "$val" ]; then return 0; fi
  done
  standards_files+=("$val")
}

if [ -f "ace/VERIFY.md" ]; then add_verify "ace/VERIFY.md"; fi
if [ -f "ace/CODING_STANDARDS.md" ]; then add_standards "ace/CODING_STANDARDS.md"; fi

if [ "$all_packages" -eq 1 ]; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    while IFS= read -r f; do
      if [ -n "$f" ] && [ -f "$f" ]; then add_verify "$f"; fi
    done < <(git ls-files '*/ace/VERIFY.md' | sort)
    while IFS= read -r f; do
      if [ -n "$f" ] && [ -f "$f" ]; then add_standards "$f"; fi
    done < <(git ls-files '*/ace/CODING_STANDARDS.md' | sort)
  else
    while IFS= read -r f; do
      f=${f#./}
      if [ -n "$f" ]; then add_verify "$f"; fi
    done < <(find . -mindepth 3 -path '*/ace/VERIFY.md' | sort)
    while IFS= read -r f; do
      f=${f#./}
      if [ -n "$f" ]; then add_standards "$f"; fi
    done < <(find . -mindepth 3 -path '*/ace/CODING_STANDARDS.md' | sort)
  fi
fi

# Walk each touched path from root down to its directory (the path itself when it is a directory).
for p in "${paths[@]+"${paths[@]}"}"; do
  p=${p#./}
  while [ "${p%/}" != "$p" ]; do p=${p%/}; done
  if [ -z "$p" ]; then continue; fi
  if [ -d "$p" ]; then dir=$p; else dir=$(dirname "$p"); fi
  if [ "$dir" = "." ]; then continue; fi
  ancestors=()
  cur="$dir"
  while [ "$cur" != "." ] && [ "$cur" != "/" ]; do
    ancestors=("$cur" "${ancestors[@]+"${ancestors[@]}"}")
    cur=$(dirname "$cur")
  done
  for a in "${ancestors[@]+"${ancestors[@]}"}"; do
    if [ -f "${a}/ace/VERIFY.md" ]; then add_verify "${a}/ace/VERIFY.md"; fi
    if [ -f "${a}/ace/CODING_STANDARDS.md" ]; then add_standards "${a}/ace/CODING_STANDARDS.md"; fi
  done
done

to_json_array() {
  if [ "$#" -eq 0 ]; then
    printf '[]'
  else
    printf '%s\n' "$@" | jq -R . | jq -s .
  fi
}

root_files_json=$(to_json_array "${root_files[@]+"${root_files[@]}"}")
auditors_json=$(to_json_array "${auditors[@]+"${auditors[@]}"}")
verify_json=$(to_json_array "${verify_files[@]+"${verify_files[@]}"}")
standards_json=$(to_json_array "${standards_files[@]+"${standards_files[@]}"}")

jq -n \
  --argjson has_ace_dir "$has_ace_dir" \
  --argjson config "$config_json" \
  --argjson root_files "$root_files_json" \
  --argjson custom_auditors "$auditors_json" \
  --argjson verify_files "$verify_json" \
  --argjson coding_standards_files "$standards_json" \
  '{
    has_ace_dir: $has_ace_dir,
    config: $config,
    root_files: $root_files,
    custom_auditors: $custom_auditors,
    verify_files: $verify_files,
    coding_standards_files: $coding_standards_files
  }'
