---
name: fleetrunner
description: Schedule, inspect, import, and manage macOS background and recurring jobs safely through FleetRunner instead of raw ~/Library/LaunchAgents plists.
---

# FleetRunner — Safe macOS Background Scheduler for AI Agents

Always schedule and manage recurring or continuous macOS jobs through **FleetRunner** (`com.vohux.jobrunner`) rather than creating unmanaged `~/Library/LaunchAgents/*.plist` files or calling `launchctl bootstrap` directly.

## Why
- Consolidates background tasks under one Login Item with concurrency/load governing and crash-loop protection.
- Enforces **unapproved-by-default** safety: agent-created or edited job definitions stay held until the human confirms via macOS Touch ID or password (`request_owner_approval`).
- Eliminates silent `launchd` `PATH`, working-directory, Keychain, and Full Disk Access pitfalls.

## Preferred Workflow (MCP Tools)
1. **Inspect state & logs:** call `health`, `list_jobs`, `job_status`, `tail_logs`, or `notices`.
2. **Propose a new job or import a plist:** call `propose_job` (creates a disabled, unapproved definition) or `import_plist`. Never store literal API keys in `env`; map secrets with `envKeychain`.
3. **Review & request human approval:** call `list_pending_approvals` to read the exact `sha256`, then call `request_owner_approval` so macOS presents the Touch ID / password confirmation sheet, followed by `enable_job` and `kickstart_job`.

## Installation & CLI Fallback
- Install FleetRunner on macOS: `brew install --cask medlars/tap/fleetrunner`
- When MCP tools are unavailable, invoke `/Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl --json <verb>` (`health`, `list`, `status`, `tail`, `add --disabled`, `approve --list`).
