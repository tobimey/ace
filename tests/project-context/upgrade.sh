#!/usr/bin/env bash
set -euo pipefail
skills=$(cd "$(dirname "$0")/../../skills" && pwd)
context="$skills/ace-help/shared/scripts/project-context.sh"
doctor="$skills/ace-setup/scripts/setup-doctor.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
mkdir ace
echo '{"autonomy":"high","review":{"fixes":"none"},"who_sets_ready":"person","communication":"product"}' > ace/config.json
cp ace/config.json before
bash "$context" | jq -e '.config.autonomy == {review_fixes:"none",ready_approved_tickets:false,close_rejected_tickets:true} and (.upgrade_warnings|length>0)' >/dev/null
bash "$doctor" | jq -e '.config_changes and (.review|index("communication")!=null)' >/dev/null
cmp before ace/config.json
bash "$doctor" --apply >/dev/null
jq -e '.communication=="product" and .autonomy.review_fixes=="none" and .review=={} and (has("who_sets_ready")|not) and (has("write_adrs")|not)' ace/config.json >/dev/null
bash "$doctor" | jq -e '.config_changes==false' >/dev/null
echo "ok: legacy overrides survive preview, upgrade and repeat"
echo '{"autonomy":{"review_fixes":"none"},"review":{"fixes":"all"},"future":false}' > ace/config.json
cp ace/config.json before
bash "$doctor" --apply | jq -e '(.review|index("review.fixes")!=null) and (.review|index("future")!=null)' >/dev/null
cmp before ace/config.json
echo "ok: conflicts and unknown settings survive"
echo '{"review":{"fixes":"simple-only"},"who_sets_ready":"planning-agents"}' > ace/config.json
bash "$doctor" --apply >/dev/null
jq -e '.autonomy=={review_fixes:"obvious",ready_approved_tickets:true}' ace/config.json >/dev/null
bash "$context" | jq -e '.upgrade_warnings==[]' >/dev/null
echo "ok: standalone aliases resolve without saving unrelated defaults"
rm ace/config.json
mkdir -p packages/api/ace
echo '## Checks' > packages/api/ace/VERIFY.md
git add packages
echo 'custom' > ace/check.sh
bash "$doctor" --apply | jq -e '.checks_missing==["packages/api/ace/VERIFY.md"] and .runner=="review" and .hooks==[]' >/dev/null
grep -qx custom ace/check.sh
test ! -e .claude/settings.json
echo "ok: package drift, custom runner and declined hooks"
rm ace/check.sh
echo '## Checks' > ace/VERIFY.md
bash "$context" | jq -e '.upgrade_warnings|length>0' >/dev/null
echo "ok: missing runner reported on ordinary reads"
rm ace/VERIFY.md
mkdir -p .agents/skills
cp -R "$skills/ace-setup" .agents/skills/
cp "$skills/ace-setup/templates/check.sh" ace/check.sh
bash .agents/skills/ace-setup/scripts/wire-hooks.sh --agents cursor >/dev/null
cmp "$skills/ace-setup/templates/runner.sh" ace/check.sh
bash ace/check.sh --help | grep -q Usage
sed 's/900/12/' .cursor/hooks.json > stale
mv stale .cursor/hooks.json
bash "$doctor" | jq -e '.hooks==[".cursor/hooks.json"]' >/dev/null
bash "$doctor" --apply >/dev/null
bash "$doctor" | jq -e '.hooks==[] and .runner=="current"' >/dev/null
test ! -e .codex/hooks.json
echo "ok: local runner and selective hook repair"
mkdir -p .claude
echo '{"hooks":{"Stop":[{"matcher":"project","hooks":[{"command":"bash ace/check.sh --hook claude","custom":true},{"command":"echo mine"}]}]}}' > .claude/settings.json
bash "$doctor" --apply >/dev/null
jq -e '.hooks.Stop|length==1 and .[0].matcher=="project" and .[0].hooks[0].custom and .[0].hooks[1].command=="echo mine"' .claude/settings.json >/dev/null
jq -e '.hooks.UserPromptSubmit|length==1' .claude/settings.json >/dev/null
echo "ok: hook upgrades preserve groups and custom properties"

printf '## Checks\n```sh\ntouch unexpected\ntouch unexpected\n```\n' > ace/VERIFY.md
printf '## Checks\n```sh\ntouch unexpected\ntrue\n```\n' > packages/api/ace/VERIFY.md
bash "$doctor" | jq -e '.duplicate_checks == [{command:"touch unexpected", files:["ace/VERIFY.md","packages/api/ace/VERIFY.md"]}]' >/dev/null
test ! -e unexpected
echo "ok: doctor lists overlapping checks without executing them"
