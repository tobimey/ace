#!/usr/bin/env bash
# Keep checks in the installed skills so fixes arrive with updates.
exec bash "$(dirname "$0")/../.agents/skills/ace-setup/templates/check.sh" "$@"
