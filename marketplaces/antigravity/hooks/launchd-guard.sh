#!/bin/bash
# PreToolUse guardrail for coding agents: block raw LaunchAgents/LaunchDaemons installs and direct agents to FleetRunner (fleetrunner MCP).
set -euo pipefail

DISPLAY_NAME="FleetRunner" \
PLUGIN_SLUG="fleetrunner" \
python3 -c '
import json, os, re, shlex, sys

try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)

if not isinstance(d, dict):
    sys.exit(0)

inp = d.get("tool_input") or d.get("input") or {}
if not isinstance(inp, dict):
    sys.exit(0)

cmd = str(inp.get("command") or inp.get("CommandLine") or "").strip()
if not cmd:
    sys.exit(0)

display_name = os.environ["DISPLAY_NAME"]
slug = os.environ["PLUGIN_SLUG"]

def block() -> None:
    sys.stderr.write(
        f"Blocked direct launchd installation: schedule background jobs through {display_name} "
        f"({slug} MCP propose_job / import_plist) so they stay governed under one Login Item and Touch ID approval.\n"
    )
    sys.exit(2)

path_re = re.compile(
    r"(?:^|/|~|\$HOME|\$\{HOME\})(?:System/)?Library/Launch(?:Agents|Daemons)(?:/|$)",
    re.IGNORECASE,
)

def is_launchd_path(tok: str) -> bool:
    return bool(path_re.search(tok))

lx = shlex.shlex(cmd, posix=True, punctuation_chars=";&|<>()\n")
lx.whitespace = " \t\r"
lx.whitespace_split = True
try:
    raw_tokens = list(lx)
except ValueError:
    low = cmd.lower()
    if "launchagents" in low or "launchdaemons" in low or re.search(
        r"\blaunchctl\s+(?:bootstrap|load|submit|enable)\b", cmd
    ):
        block()
    sys.exit(0)

tokens: list[str] = []
for tok in raw_tokens:
    if "\n" in tok and set(tok) <= set(";&|<>()\n"):
        tokens.extend(p for p in re.split(r"(\n)", tok) if p)
    else:
        tokens.append(tok)

redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>"}
seps = {";", "&", "&&", "|", "||", "(", ")", "\n"}

for i, tok in enumerate(tokens):
    if tok in redir_ops and i + 1 < len(tokens) and is_launchd_path(tokens[i + 1]):
        block()

segments: list[list[str]] = []
cur: list[str] = []
i = 0
while i < len(tokens):
    tok = tokens[i]
    if tok in seps:
        if cur:
            segments.append(cur)
            cur = []
        i += 1
    elif tok in redir_ops or tok in {"<", "<<", "<<<", "<&"}:
        if cur and cur[-1].isdigit():
            cur.pop()
        i += 2
    else:
        cur.append(tok)
        i += 1
if cur:
    segments.append(cur)

sudo_arg_flags = {"-u", "-g", "-C", "-D", "-R", "-T", "-h", "-p", "-r", "-t"}
for seg in segments:
    idx = 0
    while idx < len(seg):
        tok = seg[idx]
        base = os.path.basename(tok)
        if "=" in tok and not tok.startswith("-"):
            idx += 1
        elif base == "sudo":
            idx += 1
            while idx < len(seg) and seg[idx].startswith("-"):
                if seg[idx] in sudo_arg_flags and idx + 1 < len(seg):
                    idx += 2
                else:
                    idx += 1
        elif base in {"env", "command", "nohup", "builtin"}:
            idx += 1
            while idx < len(seg) and (
                seg[idx].startswith("-") or ("=" in seg[idx] and not seg[idx].startswith("-"))
            ):
                idx += 1
        else:
            break
    if idx >= len(seg):
        continue
    prog = os.path.basename(seg[idx])
    args = seg[idx + 1 :]
    if prog == "launchctl" and args and args[0] in {"bootstrap", "load", "submit", "enable"}:
        block()
    elif (
        prog in {"python", "python3", "node", "ruby", "perl", "swift", "osascript"}
        or prog.startswith("python3.")
    ):
        joined = " ".join(args)
        low = joined.lower()
        if ("launchagents" in low or "launchdaemons" in low) and re.search(
            r"\b(?:open|write|write_text|write_bytes|writeFile|writeFileSync|appendFile|appendFileSync|copyFile|copyFileSync|rename|renameSync|copy|copy2|copyfile|move|dump|plistlib)\b",
            joined,
        ):
            block()
        if prog == "perl" and any(a == "-i" or a.startswith("-i") for a in args) and any(is_launchd_path(a) for a in args):
            block()
    elif prog == "sed" and any(a == "-i" or a.startswith("-i") for a in args) and any(is_launchd_path(a) for a in args):
        block()
    elif prog == "tee" and any(is_launchd_path(a) for a in args):
        block()
    elif prog in {"cp", "mv", "install", "rsync", "ditto", "ln"}:
        for j, a in enumerate(args):
            if a in {"-t", "--target-directory"} and j + 1 < len(args) and is_launchd_path(args[j + 1]):
                block()
            elif a.startswith("--target-directory=") and is_launchd_path(a.split("=", 1)[1]):
                block()
        non_flags = [a for a in args if not a.startswith("-")]
        if non_flags and is_launchd_path(non_flags[-1]):
            block()
    elif prog in {"curl", "wget"}:
        for j, a in enumerate(args):
            if a in {"-o", "-O", "--output", "--output-document"} and j + 1 < len(args) and is_launchd_path(args[j + 1]):
                block()
    elif prog == "plutil" and any(a in {"-convert", "-replace", "-insert", "-remove"} for a in args) and any(is_launchd_path(a) for a in args):
        block()
    elif prog == "defaults" and args and args[0] in {"write", "delete"} and any(is_launchd_path(a) for a in args):
        block()
    elif prog == "dd" and any(a.lower().startswith("of=") and is_launchd_path(a[3:]) for a in args):
        block()
    elif prog in {"touch", "mkdir"} and any(is_launchd_path(a) for a in args if not a.startswith("-")):
        block()
'
