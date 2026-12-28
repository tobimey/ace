#!/usr/bin/env bash
# Run from the project root. Preview by default, --apply repairs only known formats.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
shared="$here/../../ace-help/shared/scripts"
case "$*" in
  "") mode=--dry-run ;;
  --apply) mode="" ;;
  *) echo "usage: setup-doctor.sh [--apply]" >&2; exit 2 ;;
esac
settings=$(bash "$shared/settings.sh")
wiring=$(bash "$here/wire-hooks.sh" --existing $mode)
if [ -z "$mode" ] && jq -e '.config_changes' <<< "$settings" >/dev/null; then
  [ ! -L ace/config.json ] || { echo "symlinked config requires review" >&2; exit 2; }
  tmp=$(mktemp ace/config.json.XXXXXX)
  trap 'rm -f "$tmp"' EXIT
  jq '.updated' <<< "$settings" > "$tmp"
  mv "$tmp" ace/config.json
fi
context=$(bash "$shared/project-context.sh" --repo-root . --all)
source "$here/../templates/check.sh"
duplicates=$(jq -r '.verify_files[]' <<< "$context" | group_checks | jq -Rs '
  [split("\n\n")[] | split("\n") | select(length > 2) | {command:.[0], files:.[1:]}]')
missing='[]'
while IFS= read -r file; do
  if ! awk '
    /^## / {checks = /^## Checks[[:space:]]*$/}
    checks && /^```/ {found=1; exit}
    END {exit !found}
  ' "$file"; then
    missing=$(jq --arg file "$file" '.+[$file]' <<< "$missing")
  fi
done < <(jq -r '.verify_files[]' <<< "$context")
jq -n --argjson duplicates "$duplicates" --argjson settings "$settings" --argjson wiring "$wiring" --argjson missing "$missing" '
  {config_changes:$settings.config_changes, review:$settings.review,
   runner:$wiring.runner, hooks:($wiring.files-["ace/check.sh"]), checks_missing:$missing, duplicate_checks:$duplicates}'
