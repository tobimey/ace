#!/usr/bin/env bash
# Keep checks in the installed skills so fixes arrive with updates.
dir=$(cd "$(dirname "$0")" && pwd)
script=.agents/skills/ace-setup/templates/check.sh
if [ -f "$dir/../$script" ]; then exec bash "$dir/../$script" "$@"; fi

# Not installed, such as in a new worktree when .agents/skills is gitignored. Say so: agents ignore exit 127.
msg="Ace checks did not run: $script is missing. Restore the installed skills (npx skills add tobimey/ace), then run bash ace/check.sh. If you cannot, say in your reply that the checks did not run."
hook="" start=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --hook) hook=${2:-} ;;
    --start) start=1 ;;
  esac
  shift
done
if [ "$start" = 1 ]; then
  if [ "$hook" = cursor ]; then echo '{"continue":true}'; fi
  exit 0
fi

# Block an agent once per session, so a failed install cannot loop. Never block when that cannot be recorded.
if [ -n "$hook" ]; then
  session=$(grep -oE '"(session_id|conversation_id)"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' | sed -n '1s/.*"\([^"]*\)"$/\1/p')
  seen="$(git -C "$dir" rev-parse --absolute-git-dir)/ace-checks-missing" || exit 0
  if grep -qxF -- "session:$session" "$seen" 2>/dev/null; then exit 0; fi
  echo "session:$session" >>"$seen" || exit 0
fi
case "$hook" in
  cursor) printf '{"followup_message":"%s"}\n' "$msg"; exit 0 ;;
  antigravity) printf '{"decision":"continue","reason":"%s"}\n' "$msg"; exit 0 ;;
esac
echo "$msg" >&2
exit 2
