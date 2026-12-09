# FleetRunner MCP & Multi-Harness Agent Plugin (`com.vohux/fleetrunner`)

**Safe Cron & `launchd` Firewall for macOS and AI Coding Agents — Cryptographic Signed Ledger + Native Touch ID Approval + 15 Stdio MCP Tools.**

[![vohux-dev/fleetrunner-plugin MCP server](https://glama.ai/mcp/servers/vohux-dev/fleetrunner-plugin/badges/score.svg)](https://glama.ai/mcp/servers/vohux-dev/fleetrunner-plugin)

- **Website & Docs:** [https://vohux.com/fleetrunner](https://vohux.com/fleetrunner) · [https://docs.vohux.com/fleetrunner/getting-started/introduction](https://docs.vohux.com/fleetrunner/getting-started/introduction)
- **Download macOS App (`v1.0.0`, Universal macOS 13+, Developer ID Signed & Apple Notarized):** [FleetRunner-1.0.0.dmg](https://downloads.vohux.com/fleetrunner/FleetRunner-1.0.0.dmg) or `brew install --cask medlars/tap/fleetrunner`
- **Plugin & MCP Bundle (`v1.0.1`):** [fleetrunner-1.0.1.mcpb](https://downloads.vohux.com/fleetrunner/fleetrunner-1.0.1.mcpb) · Official MCP Registry: `com.vohux/fleetrunner@1.0.1`

## Why FleetRunner?

AI coding agents (`Claude Code`, `Cursor`, `OpenAI Codex`, `Windsurf`, `VS Code`, `Google Antigravity`) routinely need recurring or watch-path background jobs, yet raw `~/Library/LaunchAgents/*.plist` files cause silent TCC/Keychain/PATH failures, runaway crash loops, and unreviewed persistence.

FleetRunner routes every scheduled job through a **cryptographic Ed25519 signed ledger**:
1. **Observe & Operate Approved Jobs:** `health`, `list_jobs`, `job_status`, `tail_logs`, `notices`, `list_pending_approvals`, `kickstart_job`, `run_now`, `stop_job`, `enable_job`, `disable_job`.
2. **Propose Without Self-Approving:** `propose_job`, `import_plist`, and `edit_schedule` stage validated job definitions in a **held/disabled** state.
3. **Human-in-the-Loop Touch ID Approval:** `request_owner_approval` presents a native macOS `LAContext` Touch ID / password sheet displaying bound SHA-256 hashes and full `argv` before signing the ledger.

## 1-Command Quickstart

```bash
brew install --cask medlars/tap/fleetrunner
claude mcp add fleetrunner -- /Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl mcp
```

## Transparent Pricing (Polar.sh · 15-Day Free Trial · Zero Telemetry)

- **Free Tier:** **US$0** — Up to 10 scheduled user jobs, `launchd` plist importer, live log tailing, Touch ID approval, and all 15 MCP tools.
- **FleetRunner Pro (up to 3 Macs):** **US$4.99/month** or **US$39/year** (save 35%, includes a **15-day free trial**) -> [Start 15-Day Free Trial](https://buy.polar.sh/polar_cl_9kccrespu75C5jMkuOqSBnOlxO1kYmsEIORYW1AshIG)
- **FleetRunner Team (up to 10 Macs):** **US$14.99/month** or **US$129/year** (save 28%, includes a **15-day free trial**) -> [Start Team Free Trial](https://buy.polar.sh/polar_cl_bE6CS6ISCEMh6twKLqsziRRaQMDIET7FPjXUB0OGNur)

---

## Glama MCP Server Listing

Browse FleetRunner's 15 tools, inspect schemas, check its quality score, or test the server online via [MCP Inspector](https://glama.ai/mcp/inspector) on our **[Glama MCP Server Listing](https://glama.ai/mcp/servers/vohux-dev/fleetrunner-plugin)**.
