# Changelog

## [2.1.0] - 2026-12-09
- Out-of-Band Ed25519 Sudo-Tamper Witness (`fleet witness-enroll|witness-sync|witness-status`), mode-0600 offline queue, `>24h` stale alert, and Team settings.

All notable changes to `vohux-dev/fleetrunner-plugin` (`com.vohux/fleetrunner`) are documented in this file.

## [2.0.0] - 2026-12-08

### Added
- Synced FleetRunner `v2.0.0` across all 16 AI marketplace manifests, MCPB bundle (`fleetrunner-2.0.0.mcpb`), and Homebrew Cask (`medlars/tap/fleetrunner`).
- Documented MCP 2.0 server capabilities (`fleetrunner://health`, `fleetrunner://jobs`, `fleetrunner://notices`, prompts, and `simulate_schedule`), 3-Step Zero-Terminal Setup Wizard auto-wiring, Pre-Flight Script Doctor, per-job `wait4`/`rusage` telemetry, smart hardware/mount preconditions, and Multi-Mac signed `Fleetfile.json` sync.

## [1.0.1] - 2026-12-06

### Fixed
- **`hooks/launchd-guard.sh` (Root & Antigravity Bundle):** Tokenized shell commands via `shlex` (`punctuation_chars=";&|<>()\n"`) to reliably block `cp`, `mv`, `install`, `rsync`, `ditto`, `ln`, `tee`, shell redirects (`>`, `>>`, `>|`, `&>`), subshells, trailing `;`, and inline Python/Node writes into both `Library/LaunchAgents` and `/Library/LaunchDaemons` (including paths containing spaces or `$HOME`/`~`), while preserving read-only inspection (`launchctl print`, `plutil -p`, `ls`).
- **`marketplaces/npm-mcp-package/bin/cli.js` & `marketplaces/claude-desktop-mcpb/server/index.js`:** Prevented signal-terminated native `fleetrunnerctl` processes from being masked by `process.exit(0)` (re-raising fatal signals and exiting `128 + sigNum` for ignored signals such as `SIGPIPE`), and aligned Homebrew tap instructions on `medlars/tap/fleetrunner`.
- **`marketplaces/claude-desktop-mcpb/`:** Added `package.json` (`"type": "module"`) inside both the directory and `fleetrunner-1.0.1.mcpb` archive so Node `>=18` loads `server/index.js` ESM `import` declarations cleanly.

## [1.0.0] - 2026-12-06

### Changed
- Synced FleetRunner public launch (`v1.0.0`) across all 16 AI marketplace manifests and Homebrew Cask.

## [0.1.3] - 2026-12-06

### Changed
- Synced FleetRunner multi-harness plugin and 16-store manifests to `v0.1.3`.

## [0.1.1] - 2026-12-05

### Added
- Initial public release of FleetRunner multi-harness MCP plugin (`com.vohux/fleetrunner`).
