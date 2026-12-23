#!/usr/bin/env bash
# Tests wire-hooks.sh idempotent hook wiring, preservation of existing keys, dry-run, and error handling.
# Usage: tests/wire-hooks/run.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../../skills/ace-setup/scripts/wire-hooks.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failed=0
ok() { echo "ok: $1"; }
fail() { echo "FAIL: $1: $2"; failed=1; }

# 1. Dry-run previews planned files without writing anything.
r1="$tmp/r1"
mkdir -p "$r1"
out=$(bash "$script" --repo-root "$r1" --agents claude,cursor --dry-run)
if printf '%s' "$out" | jq -e '.dry_run == true and (.files == ["ace/check.sh", ".claude/settings.json", ".cursor/hooks.json"])' >/dev/null \
  && [ ! -e "$r1/ace/check.sh" ] && [ ! -e "$r1/.claude/settings.json" ]; then
  ok "dry-run lists files without writing"
else
  fail "dry-run" "out=$out"
fi

# 2. Wires all four agents, makes ace/check.sh executable, and creates valid JSON.
r2="$tmp/r2"
mkdir -p "$r2"
out=$(bash "$script" --repo-root "$r2")
if [ -x "$r2/ace/check.sh" ] \
  && jq -e '.hooks.Stop[0].hooks[0].command | contains("ace/check.sh\" --hook claude")' "$r2/.claude/settings.json" >/dev/null \
  && jq -e '.hooks.Stop[0].hooks[0].command | contains("ace/check.sh\" --hook codex")' "$r2/.codex/hooks.json" >/dev/null \
  && jq -e '.version == 1 and (.hooks.stop[0].command == "bash ace/check.sh --hook cursor")' "$r2/.cursor/hooks.json" >/dev/null \
  && jq -e '.["ace-checks"].Stop[0].command | contains("ace/check.sh\" --hook antigravity")' "$r2/.agents/hooks.json" >/dev/null \
  && jq -e '.hooks.UserPromptSubmit[0].hooks[0].command | endswith("--hook claude --start || true")' "$r2/.claude/settings.json" >/dev/null \
  && jq -e '.hooks.UserPromptSubmit[0].hooks[0].command | endswith("--hook codex --start || true")' "$r2/.codex/hooks.json" >/dev/null \
  && jq -e '.hooks.beforeSubmitPrompt == [{command:"bash ace/check.sh --hook cursor --start || true",timeout:60}]' "$r2/.cursor/hooks.json" >/dev/null \
  && bash "$script" --repo-root "$r2" | jq -e '.files == []' >/dev/null; then
  ok "wires all four agents and executable check.sh"
else
  fail "wires all four agents" "out=$out"
fi

# 3. Idempotent merge preserves unrelated keys, mixed-group sibling hooks, similar paths, and Antigravity metadata.
r3="$tmp/r3"
mkdir -p "$r3/.claude" "$r3/.cursor" "$r3/.agents"
cat > "$r3/.claude/settings.json" <<'JSON'
{
  "permissions": {"allow": ["Read"]},
  "hooks": {
    "Stop": [
      {
        "matcher": "custom",
        "hooks": [
          {"type": "command", "command": "echo keep-sibling"},
          {"type": "command", "command": "bash ace/check.sh --hook claude", "timeout": 60}
        ]
      }
    ]
  }
}
JSON
cat > "$r3/.cursor/hooks.json" <<'JSON'
{
  "version": 2,
  "hooks": {
    "stop": [
      {"command": "bash workspace/check.sh"},
      {"command": "bash tools/ace/check.sh"},
      {"command": "echo ace/check.sh"},
      {"command": "bash ace/check.sh --hook cursor", "timeout": 60}
    ]
  }
}
JSON
cat > "$r3/.agents/hooks.json" <<'JSON'
{
  "ace-checks": {
    "description": "keep-meta",
    "Stop": [
      {"type": "command", "command": "echo ag-sibling"},
      {"type": "command", "command": "bash ace/check.sh --hook antigravity", "timeout": 60}
    ]
  }
}
JSON
bash "$script" --repo-root "$r3" --agents claude,cursor,antigravity >/dev/null
bash "$script" --repo-root "$r3" --agents claude,cursor,antigravity >/dev/null
if jq -e '.permissions.allow == ["Read"]
    and (.hooks.Stop | length == 2)
    and (.hooks.Stop[0].matcher == "custom")
    and (.hooks.Stop[0].hooks | length == 1)
    and (.hooks.Stop[0].hooks[0].command == "echo keep-sibling")
    and (.hooks.Stop[1].hooks[0].timeout == 900)' "$r3/.claude/settings.json" >/dev/null \
  && jq -e '.version == 2
    and (.hooks.stop | length == 4)
    and (.hooks.stop[0].command == "bash workspace/check.sh")
    and (.hooks.stop[1].command == "bash tools/ace/check.sh")
    and (.hooks.stop[2].command == "echo ace/check.sh")
    and (.hooks.stop[3].timeout == 900)' "$r3/.cursor/hooks.json" >/dev/null \
  && jq -e '.["ace-checks"].description == "keep-meta"
    and (.["ace-checks"].Stop | length == 2)
    and (.["ace-checks"].Stop[0].command == "echo ag-sibling")
    and (.["ace-checks"].Stop[1].timeout == 900)' "$r3/.agents/hooks.json" >/dev/null; then
  ok "idempotently replaces only ace/check.sh while preserving mixed groups, workspace/check.sh, and Antigravity metadata"
else
  fail "idempotent merge" "claude=$(cat "$r3/.claude/settings.json") cursor=$(cat "$r3/.cursor/hooks.json") ag=$(cat "$r3/.agents/hooks.json")"
fi

# 4. --agents none copies only ace/check.sh.
r4="$tmp/r4"
mkdir -p "$r4"
out=$(bash "$script" --repo-root "$r4" --agents none)
if [ -x "$r4/ace/check.sh" ] && [ ! -e "$r4/.claude" ] && printf '%s' "$out" | jq -e '.files == ["ace/check.sh"]' >/dev/null; then
  ok "--agents none installs only ace/check.sh"
else
  fail "--agents none" "out=$out"
fi

# 5. Fails cleanly with exit 2 on malformed JSON without overwriting it.
r5="$tmp/r5"
mkdir -p "$r5/.claude"
printf '{not valid json\n' > "$r5/.claude/settings.json"
set +e
bash "$script" --repo-root "$r5" --agents claude >/dev/null 2>&1
rc=$?
set -e
if [ "$rc" -eq 2 ] && [ "$(cat "$r5/.claude/settings.json")" = '{not valid json' ]; then
  ok "fails safely on malformed JSON"
else
  fail "malformed JSON" "rc=$rc content=$(cat "$r5/.claude/settings.json")"
fi

# 6. Upgrades the previous unedited launcher, and leaves an edited one for review.
r6="$tmp/r6"
templates="$here/../../skills/ace-setup/templates"
mkdir -p "$r6/ace" "$r6/.agents/skills/ace-setup/templates"
cp "$templates/check.sh" "$r6/.agents/skills/ace-setup/templates/check.sh"
cat > "$r6/ace/check.sh" <<'SH'
#!/usr/bin/env bash
# Keep checks in the installed skills so fixes arrive with updates.
exec bash "$(dirname "$0")/../.agents/skills/ace-setup/templates/check.sh" "$@"
SH
out=$(bash "$script" --repo-root "$r6" --agents none)
upgraded=$(cmp -s "$templates/runner.sh" "$r6/ace/check.sh" && echo yes || echo no)
echo '# edited' >> "$r6/ace/check.sh"
edited=$(bash "$script" --repo-root "$r6" --agents none | jq -r .runner)
if [ "$upgraded" = yes ] && [ "$(jq -r .runner <<<"$out")" = update ] && [ "$edited" = review ]; then
  ok "upgrades the previous launcher and keeps an edited one"
else
  fail "launcher upgrade" "upgraded=$upgraded edited=$edited out=$out"
fi

exit "$failed"
