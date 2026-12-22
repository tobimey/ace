#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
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

if [ -f ace/config.json ]; then
  jq -s --argjson defaults "$defaults" -f "$here/compat.jq" ace/config.json
else
  echo '{"updated":{},"config_changes":false,"review":[],"upgrade_warnings":[]}'
fi | jq --argjson defaults "$defaults" '.config = ($defaults * (.updated | del(."$schema")))'
