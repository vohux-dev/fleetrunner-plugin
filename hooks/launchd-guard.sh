#!/bin/bash
# PreToolUse guardrail for coding agents: block raw LaunchAgents plist installs and direct agents to FleetRunner (fleetrunner MCP).
set -euo pipefail

payload=$(cat)
cmd=$(python3 -c 'import json,sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
inp = d.get("tool_input") or d.get("input") or {}
print(inp.get("command") or inp.get("CommandLine") or "")
' <<<"$payload" 2>/dev/null || true)

[ -n "$cmd" ] || exit 0

if printf '%s\n' "$cmd" | grep -Eq 'launchctl[[:space:]]+(bootstrap|load)[[:space:]]|Library/LaunchAgents/[^[:space:]]+\.plist'; then
  # Allow read-only inspection (`launchctl print`, `launchctl list`, `plutil -p`, `ls`, `cat`).
  if printf '%s\n' "$cmd" | grep -Eq 'launchctl[[:space:]]+(bootstrap|load)[[:space:]]|(>|tee[[:space:]]|cp[[:space:]]|mv[[:space:]]).*Library/LaunchAgents/'; then
    printf 'Blocked direct LaunchAgents installation: schedule background jobs through %s (%s MCP propose_job / import_plist) so they stay governed under one Login Item and Touch ID approval.\n' "FleetRunner" "fleetrunner" >&2
    exit 2
  fi
fi
exit 0
