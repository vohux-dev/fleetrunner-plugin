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
ctl_abs = f"/Applications/{display_name}.app/Contents/MacOS/{slug}ctl"

def block() -> None:
    sys.stderr.write(
        f"Blocked direct launchd installation: schedule background jobs through {display_name} "
        f"({slug} MCP propose_job / import_plist) so they stay governed under one Login Item and Touch ID approval.\n"
    )
    sys.exit(2)

path_re = re.compile(r"launch(?:agents|daemons)", re.IGNORECASE)
launchctl_bad_re = re.compile(
    r"(?:^|[\s;&|(){}`!/])launchctl\s+(?:--\S+\s+|-\S+\s+)*(?:bootstrap|load|submit|enable)(?:\s|[;&|(){}`]|$)"
)

def touches_launchd(tok: str) -> bool:
    return bool(path_re.search(tok))

lx = shlex.shlex(cmd, posix=True, punctuation_chars=";&|<>()\n")
lx.whitespace = " \t\r"
lx.whitespace_split = True
try:
    raw_tokens = list(lx)
except ValueError:
    unquoted_cmd = re.sub(r"[\"\x27\\]", "", cmd)
    if touches_launchd(unquoted_cmd) or launchctl_bad_re.search(unquoted_cmd):
        block()
    sys.exit(0)

if not any(
    touches_launchd(t) or "launchctl" in t.lower()
    for t in raw_tokens
):
    sys.exit(0)

redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>", "<", "<<", "<<<", "<&", "<<-"}
out_redir_ops = {">", ">>", ">|", ">&", "&>", "&>>", "<>"}

tokens: list[str] = []
for tok in raw_tokens:
    if set(tok) <= set(";&|<>()\n") and tok not in redir_ops:
        for part in re.findall(r">>|[<>][|&]?|[&][>]{1,2}|<<-?|<<<|;|&|\||\(|\)|\n", tok):
            tokens.append(part)
    else:
        tokens.append(tok)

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
    "which", "type", "whereis", "echo", "printf",
}
sudo_arg_flags = {"-u", "-g", "-C", "-D", "-R", "-T", "-h", "-p", "-r", "-t"}
prefix_wrappers = {"env", "nohup", "time", "nice", "exec", "builtin"}
shell_interpreters = {"sh", "bash", "zsh", "dash", "ksh", "eval"}

for seg in segments:
    seg_touches_path = any(touches_launchd(t) for t in seg)

    idx = 0
    is_command_lookup = False
    while idx < len(seg):
        tok = seg[idx]
        base = os.path.basename(tok)
        if tok in {"!", "{"}:
            idx += 1
        elif "=" in tok and not tok.startswith("-"):
            if touches_launchd(tok):
                block()
            idx += 1
        elif base == "sudo":
            idx += 1
            while idx < len(seg) and seg[idx].startswith("-"):
                if seg[idx] in sudo_arg_flags and idx + 1 < len(seg):
                    idx += 2
                else:
                    idx += 1
        elif base == "command":
            idx += 1
            while idx < len(seg) and seg[idx].startswith("-"):
                if "v" in seg[idx] or "V" in seg[idx]:
                    is_command_lookup = True
                idx += 1
            if is_command_lookup:
                break
        elif base in prefix_wrappers:
            idx += 1
            while idx < len(seg) and (
                seg[idx].startswith("-") or ("=" in seg[idx] and not seg[idx].startswith("-"))
            ):
                idx += 1
        else:
            break

    if is_command_lookup:
        continue

    if idx >= len(seg):
        if seg_touches_path:
            block()
        continue

    exe = seg[idx]
    prog = os.path.basename(exe)
    args = seg[idx + 1 :]

    if prog == "launchctl":
        non_flag_args = [a for a in args if not a.startswith("-")]
        if non_flag_args and non_flag_args[0] in {"bootstrap", "load", "submit", "enable"}:
            block()
        if seg_touches_path and (not non_flag_args or non_flag_args[0] not in {"print", "list", "blame", "procinfo", "error", "help"}):
            block()
        continue

    if prog in shell_interpreters or prog in {"xargs", "find"}:
        joined = re.sub(r"[\"\x27\\]", "", " ".join(args))
        if seg_touches_path or touches_launchd(joined) or launchctl_bad_re.search(joined):
            block()
        continue

    if not seg_touches_path:
        continue

    if prog in readonly_bins:
        continue
    if prog == "plutil":
        if args and args[0] in {"-p", "-lint"} and not any(a in {"-o", "-convert", "-replace", "-insert", "-remove"} for a in args):
            continue
        block()
    if prog == "cp":
        if any(a in {"-t", "--target-directory"} or a.startswith("--target-directory=") for a in args):
            block()
        non_flags = [a for a in args if not a.startswith("-")]
        if len(non_flags) >= 2 and not touches_launchd(non_flags[-1]):
            continue
        block()
    if exe == ctl_abs and args and args[0] in {"import", "notices", "status", "list", "health"}:
        continue

    block()
'
