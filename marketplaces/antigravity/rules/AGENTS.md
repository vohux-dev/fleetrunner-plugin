# FleetRunner Background Job Routing Rule

- Never write new `*.plist` files directly into `~/Library/LaunchAgents` or `/Library/LaunchDaemons`, and never run `launchctl bootstrap` / `launchctl load` to create ad-hoc scheduled tasks.
- Route every scheduled, interval, calendar, watch-path, or continuous background job through the `fleetrunner` MCP server (`propose_job`, `import_plist`, `edit_schedule`, `request_owner_approval`, `enable_job`, `kickstart_job`).
- Never place plaintext tokens or passwords in job `env` fields; bind secrets by Keychain account name via `envKeychain`.
