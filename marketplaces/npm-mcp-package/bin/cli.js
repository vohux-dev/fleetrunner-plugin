#!/usr/bin/env node
// Universal MCP stdio launcher for FleetRunner (@vohux/fleetrunner-mcp).
// 1. On macOS with FleetRunner.app installed: spawns the signed native `/Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl mcp` binary directly.
// 2. When FleetRunner.app is not yet installed (or during cloud marketplace schema inspection on Linux):
//    serves MCP `initialize`, `ping`, and `tools/list` with full tool schemas & annotations, and returns an
//    actionable macOS install guide on `tools/call`.

import { spawn } from "node:child_process";
import { existsSync } from "node:fs";
import { constants as osConstants } from "node:os";

const DISPLAY_NAME = "FleetRunner";
const SLUG = "fleetrunner";
const VERSION = "2.3.0";
const DEFAULT_CTL = process.env.FLEETRUNNER_CTL_PATH || "/Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl";
const READ_ONLY =
  process.argv.includes("--read-only") ||
  process.env.MCP_READ_ONLY === "1" ||
  process.env.MCP_READ_ONLY === "true" ||
  process.env.FLEETRUNNER_MCP_READ_ONLY === "1";

if (process.platform === "darwin" && existsSync(DEFAULT_CTL)) {
  const args = ["mcp"];
  if (READ_ONLY) args.push("--read-only");
  const child = spawn(DEFAULT_CTL, args, { stdio: "inherit" });
  for (const sig of ["SIGINT", "SIGTERM", "SIGHUP"]) {
    process.on(sig, () => child.kill(sig));
  }
  child.on("exit", (code, signal) => {
    if (signal) {
      process.removeAllListeners(signal);
      const sigNum = osConstants.signals[signal];
      if (signal !== "SIGPIPE") {
        process.kill(process.pid, signal);
      }
      setImmediate(() => process.exit(128 + (sigNum || 1)));
      return;
    }
    process.exit(code ?? 1);
  });
} else {
  const ALL_TOOLS = [
  {
    "name": "health",
    "title": "Scheduler Health",
    "description": "Read scheduler daemon health, active alerts, Full Disk Access state, governor load, and signed-ledger status.",
    "inputSchema": {
      "type": "object",
      "properties": {},
      "additionalProperties": false
    },
    "annotations": {
      "title": "Scheduler Health",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "list_jobs",
    "title": "List Jobs",
    "description": "List all managed jobs with enabled state, current phase, next scheduled fire time, and last exit status.",
    "inputSchema": {
      "type": "object",
      "properties": {},
      "additionalProperties": false
    },
    "annotations": {
      "title": "List Jobs",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "job_status",
    "title": "Job Status",
    "description": "Inspect detailed runtime state, skip reason, crash-loop level, schedule, and log paths for a single job.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Job Status",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "tail_logs",
    "title": "Tail Job Logs",
    "description": "Read the last N lines (1..500, default 50) of a job's stdout or stderr log.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        },
        "stream": {
          "type": "string",
          "enum": [
            "stdout",
            "stderr"
          ]
        },
        "lines": {
          "type": "integer",
          "minimum": 1,
          "maximum": 500
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Tail Job Logs",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "notices",
    "title": "LaunchAgent Notices",
    "description": "List absorbed plists and native ~/Library/LaunchAgents plists that have not been imported yet.",
    "inputSchema": {
      "type": "object",
      "properties": {},
      "additionalProperties": false
    },
    "annotations": {
      "title": "LaunchAgent Notices",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "list_pending_approvals",
    "title": "Pending Approvals",
    "description": "List unapproved job files waiting for human review, including exact sha256 hashes, argv, and dangerous env flags.",
    "inputSchema": {
      "type": "object",
      "properties": {},
      "additionalProperties": false
    },
    "annotations": {
      "title": "Pending Approvals",
      "readOnlyHint": true,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "kickstart_job",
    "title": "Kickstart Job",
    "description": "Immediately start an approved job (pass kill=true to terminate and restart an already-running copy).",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        },
        "kill": {
          "type": "boolean",
          "description": "Stop a running instance before starting."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Kickstart Job",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": false,
      "openWorldHint": false
    }
  },
  {
    "name": "run_now",
    "title": "Run Job Now",
    "description": "Start an approved job immediately if idle; refuses if already running.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Run Job Now",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": false,
      "openWorldHint": false
    }
  },
  {
    "name": "stop_job",
    "title": "Stop Job",
    "description": "Stop the current run of a job without disabling future scheduled runs.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Stop Job",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "enable_job",
    "title": "Enable Job",
    "description": "Enable an approved job (refuses if a native launchd copy of the same label is still loaded).",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Enable Job",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "disable_job",
    "title": "Disable Job",
    "description": "Disable an approved job and stop any currently running instance.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Disable Job",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "propose_job",
    "title": "Propose Scheduled Job",
    "description": "Create a new disabled, unapproved job definition instead of writing a raw LaunchAgent plist. Follow with list_pending_approvals and request_owner_approval.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        },
        "program": {
          "type": "string",
          "description": "Absolute executable path (e.g. /bin/bash or /opt/homebrew/bin/python3.15)."
        },
        "args": {
          "type": "array",
          "items": {
            "type": "string"
          }
        },
        "every": {
          "type": "string",
          "description": "Interval duration such as 90s, 15m, 2h, 1d."
        },
        "calendar": {
          "type": "array",
          "items": {
            "type": "string"
          },
          "description": "Calendar specs such as 'daily 03:30' or 'weekdays 08:00'."
        },
        "continuous": {
          "type": "boolean",
          "description": "Keep the process running continuously."
        },
        "manual": {
          "type": "boolean",
          "description": "Run only on manual kickstart."
        },
        "atStart": {
          "type": "boolean",
          "description": "Also fire when the scheduler starts."
        },
        "watchPaths": {
          "type": "array",
          "items": {
            "type": "string"
          }
        },
        "workingDirectory": {
          "type": "string"
        },
        "stdout": {
          "type": "string"
        },
        "stderr": {
          "type": "string"
        },
        "notes": {
          "type": "string"
        },
        "env": {
          "type": "object",
          "additionalProperties": {
            "type": "string"
          }
        },
        "envKeychain": {
          "type": "object",
          "additionalProperties": {
            "type": "string"
          },
          "description": "Map ENV_NAME -> Keychain account name (never pass literal secrets)."
        },
        "dependsOn": {
          "type": "array",
          "items": {
            "type": "string"
          },
          "description": "Parent job labels (optionally suffixed with :on_success, :on_failure, or :on_any)."
        },
        "isOneshot": {
          "type": "boolean",
          "description": "Auto-archive after first successful exit 0 + TTL."
        },
        "oneshotTTLSeconds": {
          "type": "integer",
          "description": "Auto-archive TTL in seconds for oneshot jobs (60..604800)."
        },
        "maxWallSeconds": {
          "type": "integer",
          "description": "Hard wall-clock runtime cap in seconds (1..86400)."
        },
        "maxMemoryMB": {
          "type": "integer",
          "description": "Virtual address space cap in MB enforced via RLIMIT_AS (16..65536)."
        }
      },
      "additionalProperties": false,
      "required": [
        "label",
        "program"
      ]
    },
    "annotations": {
      "title": "Propose Scheduled Job",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": false,
      "openWorldHint": false
    }
  },
  {
    "name": "import_plist",
    "title": "Import Launchd Plist",
    "description": "Import a native launchd plist into the scheduler as a disabled, unapproved job (or pass dryRun=true to preview).",
    "inputSchema": {
      "type": "object",
      "properties": {
        "path": {
          "type": "string",
          "description": "Absolute path to the .plist file."
        },
        "dryRun": {
          "type": "boolean"
        }
      },
      "additionalProperties": false,
      "required": [
        "path"
      ]
    },
    "annotations": {
      "title": "Import Launchd Plist",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "edit_schedule",
    "title": "Edit Job Schedule",
    "description": "Update a job's schedule (--every, --calendar, --continuous, --off, --on); leaves the edited job unapproved until human confirmation.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        },
        "every": {
          "type": "string"
        },
        "calendar": {
          "type": "array",
          "items": {
            "type": "string"
          }
        },
        "continuous": {
          "type": "boolean"
        },
        "off": {
          "type": "boolean"
        },
        "on": {
          "type": "boolean"
        }
      },
      "additionalProperties": false,
      "required": [
        "label"
      ]
    },
    "annotations": {
      "title": "Edit Job Schedule",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  },
  {
    "name": "request_owner_approval",
    "title": "Request Owner Approval",
    "description": "Prompt the macOS user (Touch ID or login password) to review and sign an unapproved job file at its exact sha256.",
    "inputSchema": {
      "type": "object",
      "properties": {
        "label": {
          "type": "string",
          "description": "Job reverse-DNS label (e.g. com.example.nightly-sync)."
        },
        "sha256": {
          "type": "string",
          "description": "64-char lowercase hex sha256 from list_pending_approvals."
        }
      },
      "additionalProperties": false,
      "required": [
        "label",
        "sha256"
      ]
    },
    "annotations": {
      "title": "Request Owner Approval",
      "readOnlyHint": false,
      "destructiveHint": false,
      "idempotentHint": true,
      "openWorldHint": false
    }
  }
];
  const SUPPORTED = new Set(["2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25"]);
  const INSTALL_MSG =
    `${DISPLAY_NAME}.app (macOS 14+) is required to manage local macOS background jobs. ` +
    `Install via: brew install --cask vohux/tap/fleetrunner or https://vohux.com/fleetrunner`;

  function handleRpc(raw) {
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } });
    }
    if (!msg || typeof msg !== "object" || Array.isArray(msg)) {
      return JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32600, message: "Invalid Request" } });
    }
    const hasId = Object.prototype.hasOwnProperty.call(msg, "id");
    const id = hasId ? msg.id : null;
    if (typeof msg.method !== "string") {
      return hasId
        ? JSON.stringify({ jsonrpc: "2.0", id, error: { code: -32600, message: "Missing method" } })
        : null;
    }
    if (!hasId) return null;

    if (msg.method === "initialize") {
      const reqVer = msg.params?.protocolVersion || "2024-11-05";
      const protocolVersion = SUPPORTED.has(reqVer) ? reqVer : "2024-11-05";
      return JSON.stringify({
        jsonrpc: "2.0",
        id,
        result: {
          protocolVersion,
          capabilities: { tools: { listChanged: false } },
          serverInfo: { name: SLUG, title: DISPLAY_NAME, version: VERSION },
          instructions: INSTALL_MSG,
        },
      });
    }
    if (msg.method === "ping") {
      return JSON.stringify({ jsonrpc: "2.0", id, result: {} });
    }
    if (msg.method === "tools/list") {
      const tools = READ_ONLY
        ? ALL_TOOLS.filter((t) => t.annotations?.readOnlyHint === true)
        : ALL_TOOLS;
      return JSON.stringify({ jsonrpc: "2.0", id, result: { tools } });
    }
    if (msg.method === "tools/call") {
      return JSON.stringify({
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify({ ok: false, error: { code: "appNotInstalled", message: INSTALL_MSG } }) }],
          isError: true,
        },
      });
    }
    return JSON.stringify({
      jsonrpc: "2.0",
      id,
      error: { code: -32601, message: `Method not found: ${msg.method}` },
    });
  }

  let buf = Buffer.alloc(0);
  process.stdin.on("data", (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    while (buf.length > 0) {
      const nl = buf.indexOf(0x0a);
      if (nl === -1) break;
      const firstLine = buf.subarray(0, nl).toString("utf8").replace(/\r$/, "");
      if (firstLine.toLowerCase().startsWith("content-length:")) {
        const len = Number.parseInt(firstLine.slice("content-length:".length).trim(), 10);
        const sepCrLf = buf.indexOf("\r\n\r\n");
        const sepLf = buf.indexOf("\n\n");
        let bodyStart = -1;
        if (sepCrLf !== -1 && (sepLf === -1 || sepCrLf < sepLf)) bodyStart = sepCrLf + 4;
        else if (sepLf !== -1) bodyStart = sepLf + 2;
        if (bodyStart === -1 || buf.length < bodyStart + len) break;
        const body = buf.subarray(bodyStart, bodyStart + len).toString("utf8");
        buf = buf.subarray(bodyStart + len);
        const reply = handleRpc(body);
        if (reply) {
          const byteLen = Buffer.byteLength(reply, "utf8");
          process.stdout.write(`Content-Length: ${byteLen}\r\n\r\n${reply}`);
        }
      } else {
        buf = buf.subarray(nl + 1);
        if (!firstLine.trim()) continue;
        const reply = handleRpc(firstLine);
        if (reply) process.stdout.write(reply + "\n");
      }
    }
  });
}
