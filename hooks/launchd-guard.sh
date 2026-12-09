#!/bin/bash
# PreToolUse guardrail for coding agents: block raw LaunchAgents/LaunchDaemons installs and direct agents to FleetRunner (fleetrunner MCP).
set -euo pipefail

DISPLAY_NAME="FleetRunner" \
PLUGIN_SLUG="fleetrunner" \
CTL_ABS="/Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl" \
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

raw_cmd = str(inp.get("command") or inp.get("CommandLine") or "").strip()
if not raw_cmd:
    sys.exit(0)

display_name = os.environ["DISPLAY_NAME"]
slug = os.environ["PLUGIN_SLUG"]
ctl_abs = os.environ["CTL_ABS"]

def block() -> None:
    sys.stderr.write(
        f"Blocked direct launchd installation: schedule background jobs through {display_name} "
        f"({slug} MCP propose_job / import_plist) so they stay governed under one Login Item and Touch ID approval.\n"
    )
    sys.exit(2)

trigger_re = re.compile(r"launch(?:agents|daemons)|launchctl", re.IGNORECASE)
folded_raw = re.sub(r"[\"\x27\\\r\n]", "", raw_cmd)
if not trigger_re.search(folded_raw):
    sys.exit(0)

# Check both raw_cmd and folded_raw BEFORE comment stripping so heredocs (`<<`),
# command/process substitutions (`$(...)`, `<(...)`, `>(...)`, backticks), and
# backslash-newline-split `$\<newline>(` inside double quotes can never execute.
for candidate in (raw_cmd, folded_raw):
    if any(op in candidate for op in ("$(", "$[", "`", "<<", "<(", ">(")):
        block()

def is_safe_non_launchd_dest(p: str) -> bool:
    if not p:
        return False
    if p == "/dev/null":
        return True
    if any(c in p for c in "$*?[{`\r\n"):
        return False
    clean = re.sub(r"[\"\x27\\]", "", p)
    if trigger_re.search(clean):
        return False
    exp = os.path.expanduser(p)
    abs_p = os.path.abspath(exp)
    for cand in (
        exp,
        abs_p,
        os.path.realpath(abs_p),
        os.path.realpath(os.path.dirname(abs_p)),
    ):
        if trigger_re.search(cand):
            return False
    return True

def strip_continuations_and_comments(s: str) -> str:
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
        elif ch == "\x27" and not in_dq:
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
            # Note: `\r` is NOT whitespace in Bash default IFS; only space, tab, newline, and metacharacters start `#` comments.
            word_boundary = ch in " \t\n;&|()<>"
            out.append(ch)
            i += 1
    return "".join(out)

cmd = strip_continuations_and_comments(raw_cmd)

lx = shlex.shlex(cmd, posix=True, punctuation_chars=";&|<>()\n")
lx.commenters = ""
lx.whitespace = " \t"
lx.whitespace_split = True
try:
    raw_tokens = list(lx)
except ValueError:
    block()

if not raw_tokens:
    sys.exit(0)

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
        if not is_safe_non_launchd_dest(target):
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
    sys.exit(0)

readonly_bins = {
    "ls", "stat", "file", "head", "tail", "cat", "grep", "egrep", "fgrep", "rg",
    "shasum", "sha256sum", "md5", "wc", "diff", "cmp", "realpath", "dirname", "basename",
}
system_dirs = {"/bin", "/usr/bin", "/usr/sbin", "/sbin", "/opt/homebrew/bin", "/usr/local/bin"}

for seg in segments:
    idx = 0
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

    if exe == ctl_abs:
        ctl_args = [a for a in args if a not in {"--json", "-j"}]
        if ctl_args and ctl_args[0] in {"import", "notices", "status", "list", "health"}:
            continue
        block()

    if exe != prog and os.path.dirname(exe) not in system_dirs:
        block()

    if prog in {"which", "type", "whereis"}:
        if args and all(not a.startswith("-") for a in args):
            continue
        block()
    if prog == "echo":
        continue
    if prog == "printf":
        if not any(a == "-v" or a.startswith("-v") for a in args):
            continue
        block()
    if prog in readonly_bins:
        if prog == "rg" and any(a == "--pre" or a.startswith("--pre=") for a in args):
            block()
        continue
    if prog == "cp":
        if any(a == "-t" or a.startswith("-t") or a.startswith("--target-directory") for a in args):
            block()
        pos: list[str] = []
        skip_opts = False
        for a in args:
            if skip_opts:
                pos.append(a)
            elif a == "--":
                skip_opts = True
            elif not a.startswith("-"):
                pos.append(a)
        if len(pos) >= 2 and is_safe_non_launchd_dest(pos[-1]):
            continue
        block()
    if prog == "git":
        git_ro = {
            "status", "diff", "log", "show", "grep", "blame", "rev-parse",
            "ls-files", "ls-tree", "cat-file", "branch", "tag", "remote",
            "describe", "shortlog",
        }
        git_flag0 = {
            "--no-pager", "--paginate", "-p", "--bare", "--no-replace-objects",
            "--literal-pathspecs", "--glob-pathspecs", "--noglob-pathspecs", "--icase-pathspecs",
        }
        git_flag1 = {"-C", "--git-dir", "--work-tree", "--namespace"}
        gi = 0
        git_paths: list[str] = [os.getcwd()]
        while gi < len(args):
            ga = args[gi]
            if ga in git_flag0:
                gi += 1
            elif ga in git_flag1:
                if gi + 1 >= len(args):
                    block()
                if ga != "--namespace":
                    git_paths.append(args[gi + 1])
                gi += 2
            elif any(ga.startswith(pfx) for pfx in ("--git-dir=", "--work-tree=", "--namespace=")):
                if not ga.startswith("--namespace="):
                    git_paths.append(ga.split("=", 1)[1])
                gi += 1
            elif ga.startswith("-"):
                block()
            else:
                break
        if gi < len(args) and all(is_safe_non_launchd_dest(gp) for gp in git_paths):
            sub = args[gi]
            if sub in git_ro or sub in {"commit", "add"}:
                continue
        block()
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

    block()
'
