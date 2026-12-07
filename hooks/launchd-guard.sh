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

# 1. Unconditionally block launchctl registration/loading verbs anywhere in the command.
if re.search(r"(?:^|[\s;&|(){}`!])(?:/bin/)?launchctl\s+(?:bootstrap|load|submit|enable)(?:\s|[;&|(){}`]|$)", cmd):
    block()

# 2. Fast-path commands that never mention LaunchAgents or LaunchDaemons.
if not re.search(r"launch(?:agents|daemons)", cmd, re.IGNORECASE):
    sys.exit(0)

# 3. Default-deny allowlist whenever LaunchAgents or LaunchDaemons is referenced:
#    fail closed unless every command segment touching those paths is a pure read-only inspection.
path_re = re.compile(r"launch(?:agents|daemons)", re.IGNORECASE)

def touches_launchd(tok: str) -> bool:
    return bool(path_re.search(tok))

lx = shlex.shlex(cmd, posix=True, punctuation_chars=";&|<>()\n")
lx.whitespace = " \t\r"
lx.whitespace_split = True
try:
    raw_tokens = list(lx)
except ValueError:
    block()

redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>", "<", "<<", "<<<", "<&", "<<-"}
out_redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>"}

tokens: list[str] = []
for tok in raw_tokens:
    if set(tok) <= set(";&|<>()\n") and tok not in redir_ops:
        # Split compound punctuation such as `\n<`, `)|`, `|&`, `&|` cleanly.
        for part in re.findall(r">>|[<>][|&]?|[&][>]{1,2}|<<-?|<<<|;|&|\||\(|\)|\n", tok):
            tokens.append(part)
    else:
        tokens.append(tok)

# Block any output redirection targeting LaunchAgents/LaunchDaemons (or missing target).
for i, tok in enumerate(tokens):
    if tok in out_redir_ops:
        if i + 1 >= len(tokens) or touches_launchd(tokens[i + 1]):
            block()

seps = {";", "&", "&&", "|", "||", "|&", "&|", "(", ")", "\n", "{", "}"}
segments: list[list[str]] = []
cur: list[str] = []
i = 0
while i < len(tokens):
    tok = tokens[i]
    if tok in seps or (set(tok) <= set(";&|()\n") and tok not in redir_ops):
        if cur:
            segments.append(cur)
            cur = []
        i += 1
    elif tok in redir_ops:
        if cur and cur[-1].isdigit():
            cur.pop()
        i += 2
    else:
        cur.append(tok)
        i += 1
if cur:
    segments.append(cur)

readonly_bins = {
    "ls", "stat", "file", "head", "tail", "cat", "grep", "egrep", "fgrep", "rg",
    "shasum", "sha256sum", "md5", "wc", "diff", "cmp", "realpath", "dirname", "basename",
}
prefix_wrappers = {"command", "builtin", "nohup", "time", "nice"}

for seg in segments:
    if not any(touches_launchd(t) for t in seg):
        # Even in segments without a literal path, block launchctl registration verbs.
        for k, t in enumerate(seg):
            if os.path.basename(t) == "launchctl" and k + 1 < len(seg) and seg[k + 1] in {"bootstrap", "load", "submit", "enable"}:
                block()
        continue

    idx = 0
    while idx < len(seg):
        tok = seg[idx]
        base = os.path.basename(tok)
        if tok in {"!", "{"}:
            idx += 1
        elif "=" in tok and not tok.startswith("-"):
            if touches_launchd(tok):
                block()
            idx += 1
        elif base in prefix_wrappers:
            idx += 1
            while idx < len(seg) and seg[idx].startswith("-"):
                idx += 1
        else:
            break

    if idx >= len(seg):
        block()

    prog = os.path.basename(seg[idx])
    args = seg[idx + 1 :]

    if prog in readonly_bins:
        continue
    if prog == "plutil":
        if args and args[0] in {"-p", "-lint"} and not any(a in {"-o", "-convert", "-replace", "-insert", "-remove"} for a in args):
            continue
        block()
    if prog == "launchctl":
        if args and args[0] in {"print", "list", "blame", "procinfo", "error", "help"}:
            continue
        block()
    if prog == "cp":
        # Allow copying OUT of LaunchAgents/LaunchDaemons to an outside backup path only.
        if any(a in {"-t", "--target-directory"} or a.startswith("--target-directory=") for a in args):
            block()
        non_flags = [a for a in args if not a.startswith("-")]
        if len(non_flags) >= 2 and not touches_launchd(non_flags[-1]):
            continue
        block()
    if prog.endswith("ctl") and args and args[0] in {"import", "notices", "status", "list", "health"}:
        continue

    # Any other executable (mv, install, tee, sudo, exec, bash/sh, python, node, tar, xargs, find, etc.) is blocked!
    block()
'
