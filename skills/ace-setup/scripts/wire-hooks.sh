#!/usr/bin/env bash
# Install checks or refresh only previously selected hooks (--existing).
# Usage: wire-hooks.sh [--repo-root DIR] [--agents claude,codex,cursor,antigravity] [--dry-run]
#   --repo-root DIR  repository root (default: git rev-parse --show-toplevel, else pwd)
#   --agents LIST    comma-separated list of agents (default: claude,codex,cursor,antigravity; "none" copies only ace/check.sh)
#   --dry-run        print planned file changes without writing
# Needs bash and jq. Exit 0 on success, 2 on bad input or malformed existing JSON.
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

here=$(cd "$(dirname "$0")" && pwd)
template="$here/../templates/check.sh"
[ -r "$template" ] || die_usage "missing check.sh template at '$template'"

repo_root=""
agents_csv="claude,codex,cursor,antigravity"
dry_run=0
existing_only=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo-root) [ "$#" -ge 2 ] || die_usage "missing value for --repo-root"; repo_root=$2; shift 2 ;;
    --agents) [ "$#" -ge 2 ] || die_usage "missing value for --agents"; agents_csv=$2; shift 2 ;;
    --existing) existing_only=1; shift ;;
    --dry-run) dry_run=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die_usage "unknown option '$1'" ;;
  esac
done

if [ -z "$repo_root" ]; then
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
else
  [ -d "$repo_root" ] || die_usage "repo root '$repo_root' does not exist"
  repo_root=$(cd "$repo_root" && pwd -P)
fi

agents=()
if [ "$agents_csv" != "none" ] && [ -n "$agents_csv" ]; then
  IFS=',' read -r -a raw_agents <<< "$agents_csv"
  for a in "${raw_agents[@]}"; do
    a=$(printf '%s' "$a" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')
    [ -n "$a" ] || continue
    case "$a" in
      claude|codex|cursor|antigravity) agents+=("$a") ;;
      *) die_usage "unknown agent '$a' (expected claude, codex, cursor, antigravity, or none)" ;;
    esac
  done
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Matches complete Ace-generated hook commands only (never e.g. tools/ace/check.sh or echo ace/check.sh).
ace_cmd_re='^bash ("\$CLAUDE_PROJECT_DIR/ace/check\.sh"|"\$\(git rev-parse --show-toplevel\)/ace/check\.sh"|ace/check\.sh) --hook (claude|codex|cursor|antigravity)( --start \|\| true)?$'

read_existing_json() {
  local path=$1
  if [ -f "$path" ]; then
    jq -e 'type == "object"' "$path" >/dev/null 2>&1 || die_usage "malformed or non-object JSON in '$path'"
    cat "$path"
  else
    printf '{}'
  fi
}

merge_claude_or_codex() {
  local existing=$1 cmd=$2
  printf '%s' "$existing" | jq --arg cmd "$cmd" --arg re "$ace_cmd_re" '
    .hooks = (.hooks // {}) |
    .hooks.Stop = (
      ((.hooks.Stop // []) | map(
        if (.hooks | type) == "array" then
          .hooks |= map(select(((.command // "") | test($re)) | not))
        else . end
      ) | map(select(((.hooks | type) != "array") or ((.hooks | length) > 0))))
      + [{"hooks": [{"type": "command", "command": $cmd, "timeout": 900}]}]
    )
  '
}

merge_cursor() {
  local existing=$1
  printf '%s' "$existing" | jq --arg re "$ace_cmd_re" '
    .version = (.version // 1) |
    .hooks = (.hooks // {}) |
    .hooks.stop = (
      ((.hooks.stop // []) | map(select(((.command // "") | test($re)) | not)))
      + [{"command": "bash ace/check.sh --hook cursor", "timeout": 900}]
    )
  '
}

merge_antigravity() {
  local existing=$1
  printf '%s' "$existing" | jq --arg re "$ace_cmd_re" '
    .["ace-checks"] = (.["ace-checks"] // {}) |
    .["ace-checks"].Stop = (
      ((.["ace-checks"].Stop // []) | map(select(((.command // "") | test($re)) | not)))
      + [{
        "type": "command",
        "command": "bash \"$(git rev-parse --show-toplevel)/ace/check.sh\" --hook antigravity",
        "timeout": 900
      }]
    )
  '
}

# Adds the prompt hook next to an Ace end-of-turn hook. "|| true" because exit 2 would block the prompt.
# Antigravity has no event that fires once per prompt.
add_start_hook() {
  local agent=$1
  jq --arg re "$ace_cmd_re" --arg agent "$agent" '
    def ace: (.command? // "") | test($re);
    (if $agent == "cursor" then ["stop", "beforeSubmitPrompt"] else ["Stop", "UserPromptSubmit"] end) as [$stop, $prompt] |
    def entries($event): [(.hooks[$event] // [])[] | if $agent == "cursor" then . else .hooks[]? end | select(ace)];
    if $agent == "antigravity" or (entries($stop) | length) == 0 or (entries($prompt) | length) > 0 then . else
      ((entries($stop) | last | .command) + " --start || true") as $command |
      .hooks[$prompt] = (.hooks[$prompt] // []) + [
        if $agent == "cursor" then {command: $command, timeout: 60}
        else {hooks: [{type: "command", command: $command, timeout: 60}]} end]
    end
  '
}

changed=()

check_dest="$repo_root/ace/check.sh"
runner=current
source_file="$template"
local_template="$repo_root/.agents/skills/ace-setup/templates/check.sh"
if [ "$template" -ef "$local_template" ] || cmp -s "$template" "$local_template"; then
  source_file="$here/../templates/runner.sh"
fi
if [ -L "$check_dest" ]; then
  runner=review
elif [ ! -f "$check_dest" ]; then
  runner=missing
elif ! cmp -s "$check_dest" "$source_file"; then
  # Only replace known, unedited Ace releases.
  case "$(git hash-object --no-filters "$check_dest")" in
    390ceb38270bc92f7be26f4ea4fad7c4721e84a3|d62b292c2958d82589d943a574fea4c026d1199b|f62f9dbe88ab66d0b369131315b8baecedf290e8|2b6b606bbeb159630dc212509fdfffcb737d4bb6|1cf09295882c911d78f497c21ea2ef390d7772de|28516f5b1c44bb78fe0c12d5d0bbaeb52c20c132|c75c0bc9136d0d4dae04b60c97b3722e26d050e9)
      runner=update ;;
    *) runner=review ;;
  esac
elif [ ! -x "$check_dest" ]; then
  runner=update
fi
if [ "$runner" = missing ] && [ "$existing_only" = 1 ] && [ ! -f "$repo_root/ace/VERIFY.md" ]; then
  runner=absent
fi
if [ "$runner" = update ] || [ "$runner" = missing ]; then
  changed+=("ace/check.sh")
  if [ "$dry_run" = 0 ]; then
    mkdir -p "$repo_root/ace"
    cp "$source_file" "$check_dest"
    chmod +x "$check_dest"
  fi
fi

for agent in "${agents[@]+"${agents[@]}"}"; do
  case "$agent" in
    claude)
      rel_path=".claude/settings.json"
      existing=$(read_existing_json "$repo_root/$rel_path")
      merged=$(merge_claude_or_codex "$existing" 'bash "$CLAUDE_PROJECT_DIR/ace/check.sh" --hook claude')
      ;;
    codex)
      rel_path=".codex/hooks.json"
      existing=$(read_existing_json "$repo_root/$rel_path")
      merged=$(merge_claude_or_codex "$existing" 'bash "$(git rev-parse --show-toplevel)/ace/check.sh" --hook codex')
      ;;
    cursor)
      rel_path=".cursor/hooks.json"
      existing=$(read_existing_json "$repo_root/$rel_path")
      merged=$(merge_cursor "$existing")
      ;;
    antigravity)
      rel_path=".agents/hooks.json"
      existing=$(read_existing_json "$repo_root/$rel_path")
      merged=$(merge_antigravity "$existing")
      ;;
  esac

  if [ "$existing_only" = 1 ]; then
    case "$agent" in
      claude|codex) entries='.hooks.Stop[]?.hooks[]?' ;;
      cursor) entries='.hooks.stop[]?' ;;
      antigravity) entries='.["ace-checks"].Stop[]?' ;;
    esac
    # Keep matchers, ordering, sibling commands and extra hook properties.
    merged=$(jq --arg re "$ace_cmd_re" --argjson target "$merged" "
      ([\$target | $entries] | last) as \$canonical |
      ($entries | select(.command? | strings | test(\$re))) |= . + \$canonical
    " <<< "$existing")
  fi
  # A customized check.sh may not know --start.
  if [ "$runner" != review ]; then merged=$(add_start_hook "$agent" <<< "$merged"); fi
  if jq -e --argjson merged "$merged" '. == $merged' <<< "$existing" >/dev/null; then continue; fi
  [ ! -L "$repo_root/$rel_path" ] || die_usage "refusing to replace symlink $rel_path"
  if [ "$dry_run" -eq 1 ]; then
    changed+=("$rel_path")
  else
    mkdir -p "$(dirname "$repo_root/$rel_path")"
    printf '%s\n' "$merged" > "$tmp/out.json"
    mv "$tmp/out.json" "$repo_root/$rel_path"
    changed+=("$rel_path")
  fi
done

files_json=$(printf '%s\n' "${changed[@]+"${changed[@]}"}" | jq -R . | jq -s 'map(select(length>0))')
jq -n --argjson dry_run "$([ "$dry_run" -eq 1 ] && echo true || echo false)" --arg runner "$runner" --argjson files "$files_json" \
  '{dry_run: $dry_run, files: $files, runner: $runner}'
