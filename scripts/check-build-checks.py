#!/usr/bin/env python3
"""Fail on a build check that can never fail.

The build scripts run with `set -e`, which ignores two forms (bash's manual, "set -e"):
  - `A && B`: when A fails, nothing stops. Only B counts.
  - `! cmd`: never stops the script, whatever cmd does.
About 55 checks in build.sh had one of these and passed when the thing they check was
broken (2026-12-08). Write `A; B` and `( ! cmd )` instead, and `if A; then B; fi` when B
should run only if A holds. Inside `( … )` and `{ …; }` the same goes for every command
but the last, whose status is the group's.

They also run with `pipefail`, so `cmd | grep -q x` fails at random: grep stops at the
first match, and cmd's next write fails (SIGPIPE, or BrokenPipeError in Python). Write
`cmd | grep x >/dev/null`, which reads everything.

    python3 scripts/check-build-checks.py            # the scripts that run build checks
    python3 scripts/check-build-checks.py FILE...
"""
import re
import sys

FILES = ["build_files/build.sh", "build_files/build-packages.sh", "nvidia/build.sh",
         "nvidia/checks.sh", "installer/build.sh"]


def commands(line):
    """Split one line on ;, && and || outside quotes and brackets: [(sep, text), ...]."""
    out, cur, quote, depth, sep, k = [], "", None, 0, None, 0
    while k < len(line):
        c = line[k]
        if quote:
            cur += c
            if c == "\\" and quote == '"':
                cur += line[k + 1:k + 2]
                k += 2
                continue
            if c == quote:
                quote = None
            k += 1
            continue
        if c in "'\"":
            quote = c
        elif c == "#" and depth == 0 and (k == 0 or line[k - 1] in " \t;"):
            break
        elif line[k:k + 2] in ("[[", "$("):   # both characters, or ( counts twice
            depth += 1
            cur += line[k:k + 2]
            k += 2
            continue
        elif line[k:k + 2] == "]]" or c in ")}":
            depth -= 1
        elif c in "({":
            depth += 1
        if depth == 0:
            for t in ("&&", "||", ";"):
                if line.startswith(t, k):
                    out.append((sep, cur.strip()))
                    cur, sep = "", t
                    k += len(t)
                    break
            else:
                cur += c
                k += 1
            continue
        cur += c
        k += 1
    out.append((sep, cur.strip()))
    return out


def groups(text):
    """The and-or lists of one line or group body: [[(sep, cmd), ...], ...]."""
    out, group = [], []
    for sep, cmd in commands(text) + [(";", "")]:
        if sep in (None, ";") and group:
            out.append(group)
            group = []
        if cmd or sep not in (None, ";"):
            group.append((sep, cmd))
    return out


def masked(text, inner=False):
    """Lists set -e ignores. In a ( ) or { } body the last list counts: it's the status."""
    found = []
    gs = groups(text)
    for i, group in enumerate(gs):
        ops = [s for s, _ in group[1:]]
        first = re.sub(r"^(then|do|else)\s+", "", group[0][1])
        last = inner and i == len(gs) - 1
        if not last and "||" not in ops and ("&&" in ops or first.startswith("! ")):
            found.append(" ".join(f"{s} {c}" if s else c for s, c in group))
        for _, cmd in group:
            if len(cmd) > 1 and (cmd[0], cmd[-1]) in (("(", ")"), ("{", "}")):
                found += masked(cmd[1:-1].strip().rstrip(";"), inner=True)
    return found


def check(path):
    bad = 0
    lines = open(path, encoding="utf-8").read().split("\n")
    heredoc = None
    n = 0
    while n < len(lines):
        line, start = lines[n], n + 1
        while line.endswith("\\") and n + 1 < len(lines):
            n += 1
            line = line[:-1] + " " + lines[n].strip()
        n += 1
        if heredoc:
            if line.strip() == heredoc:
                heredoc = None
            continue
        m = re.search(r"<<-?\s*['\"]?(\w+)", line)
        if m and "<<<" not in line:
            heredoc = m.group(1)
        text = line.strip()
        if not text or text.startswith("#"):
            continue
        code = "".join(c for _, c in commands(text))   # without the comment
        if re.search(r"\|\s*grep\s+-[A-Za-z]*q", code):
            print(f"{path}:{start}: grep -q in a pipe fails at random with pipefail; "
                  f"write grep ... >/dev/null: {text[:100]}")
            bad += 1
        if re.match(r"(if|elif|while|until)\b", text):
            continue
        for found in masked(text):
            print(f"{path}:{start}: set -e ignores this; write A; B or ( ! cmd ): {found[:120]}")
            bad += 1
    return bad


bad = sum(check(p) for p in (sys.argv[1:] or FILES))
if bad:
    sys.exit(f"{bad} build check(s) can't be trusted (see above).")
print("Build checks: OK")
