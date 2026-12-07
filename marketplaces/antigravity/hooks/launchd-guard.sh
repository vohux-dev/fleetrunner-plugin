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

def strip_continuations(s: str) -> str:
    out: list[str] = []
    in_sq = False
    in_dq = False
    in_comment = False
    word_boundary = True
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if in_comment:
            if ch == "\n":
                in_comment = False
                word_boundary = True
                out.append(ch)
            i += 1
        elif ch == "'"'"'" and not in_dq:
            in_sq = not in_sq
            word_boundary = False
            out.append(ch)
            i += 1
        elif ch == "\"" and not in_sq:
            in_dq = not in_dq
            word_boundary = False
            out.append(ch)
            i += 1
        elif ch == "#" and not in_sq and not in_dq and word_boundary:
            in_comment = True
            i += 1
        elif ch == "\\" and not in_sq and i + 1 < n:
            if s[i + 1] == "\n":
                i += 2
            else:
                word_boundary = False
                out.append(s[i : i + 2])
                i += 2
        else:
            word_boundary = ch in " \t\r\n;&|()<>"
            out.append(ch)
            i += 1
    return "".join(out)

cmd = strip_continuations(cmd)

display_name = os.environ["DISPLAY_NAME"]
slug = os.environ["PLUGIN_SLUG"]
ctl_abs = f"/Applications/{display_name}.app/Contents/MacOS/{slug}ctl"

def block() -> None:
    sys.stderr.write(
        f"Blocked direct launchd installation: schedule background jobs through {display_name} "
        f"({slug} MCP propose_job / import_plist) so they stay governed under one Login Item and Touch ID approval.\n"
    )
    sys.exit(2)

trigger_re = re.compile(r"launch(?:agents|daemons)|launchctl", re.IGNORECASE)

lx = shlex.shlex(cmd, posix=True, punctuation_chars=";&|<>()\n")
lx.commenters = ""
lx.whitespace = " \t\r"
lx.whitespace_split = True
try:
    raw_tokens = list(lx)
except ValueError:
    unquoted = re.sub(r"[\"\x27\\]", "", cmd)
    if trigger_re.search(unquoted):
        block()
    sys.exit(0)

unquoted_all = re.sub(r"[\"\x27\\]", "", cmd)
if not any(trigger_re.search(t) for t in raw_tokens) and not trigger_re.search(unquoted_all):
    sys.exit(0)

# Once LaunchAgents, LaunchDaemons, or launchctl appears anywhere in the command,
# enforce a strict whole-command read-only allowlist across EVERY segment:
# - No command substitutions (`$(...)` or backticks)
# - No file output redirections (only `/dev/null` or fd duplications `2>&1`)
# - Every pipeline/list segment must be a pure read-only inspection utility or pinned fleetrunnerctl.
if "$(" in cmd or "`" in cmd:
    block()

redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>", "<", "<<", "<<<", "<&", "<<-"}
out_redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>"}
in_redir_ops = {"<", "<<", "<<<", "<&", "<<-"}

tokens: list[str] = []
for tok in raw_tokens:
    if set(tok) <= set(";&|<>()\n") and tok not in redir_ops:
        for part in re.findall(r">>|[<>][|&]?|[&][>]{1,2}|<<-?|<<<|;|&|\||\(|\)|\n", tok):
            tokens.append(part)
    else:
        tokens.append(tok)

for i, tok in enumerate(tokens):
    if tok in out_redir_ops:
        if i + 1 >= len(tokens):
            block()
        target = tokens[i + 1]
        if tok == ">&" and target.isdigit():
            continue
        if target != "/dev/null":
            block()
    elif tok in in_redir_ops:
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
    elif tok in out_redir_ops:
        if cur and cur[-1].isdigit():
            cur.pop()
        i += 2
    else:
        cur.append(tok)
        i += 1
if cur:
    segments.append(cur)

if not segments:
    block()

readonly_bins = {
    "ls", "stat", "file", "head", "tail", "cat", "grep", "egrep", "fgrep", "rg",
    "shasum", "sha256sum", "md5", "wc", "diff", "cmp", "realpath", "dirname", "basename",
}

for seg in segments:
    idx = 0
    # Allow bare `sudo` (no flags such as `-D`/`--chdir`/`-u`) or `command -v`/`-V` only.
    if seg[idx] == "sudo" or seg[idx] == "/usr/bin/sudo":
        idx += 1
        if idx >= len(seg) or seg[idx].startswith("-"):
            block()
    elif seg[idx] == "command":
        if len(seg) >= 3 and seg[1] in {"-v", "-V"} and all(not a.startswith("-") for a in seg[2:]):
            continue
        block()

    if idx >= len(seg):
        block()

    exe = seg[idx]
    prog = os.path.basename(exe)
    args = seg[idx + 1 :]

    if prog in {"which", "type", "whereis"}:
        if args and all(not a.startswith("-") for a in args):
            continue
        block()
    if prog in readonly_bins:
        continue
    if prog == "plutil":
        if args and args[0] in {"-p", "-lint"} and not any(
            a in {"-o", "-convert", "-replace", "-insert", "-remove"} or a.startswith("-o")
            for a in args
        ):
            continue
        block()
    if prog == "launchctl":
        if args and args[0] in {"print", "list", "blame", "procinfo", "error", "help"}:
            continue
        block()
    if exe == ctl_abs and args and args[0] in {"import", "notices", "status", "list", "health"}:
        continue

    block()
'
