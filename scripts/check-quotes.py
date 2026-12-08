#!/usr/bin/env python3
"""Fail on an apostrophe inside a single-quoted shell block.

Recipes and helpers run admin steps as `pkexec sh -c '...'`, many lines long. A word
like "can't" in a comment or message inside that block ends the quotes early, and
the rest runs in the wrong shell: `ujust install-1password` stopped with "repo:
unbound variable" for everyone (2026-12-08). bash -n can't see it, because the quotes
still pair up further down. An apostrophe between two letters is never the closing
quote, so this flags exactly that.

    python3 scripts/check-quotes.py            # the recipes and our helpers
    python3 scripts/check-quotes.py FILE...
"""
import glob
import re
import sys

OPEN = re.compile(r"\b(?:sh|bash) -c '")


def check(path):
    bad = 0
    inside = None
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().split("\n")
    for n, line in enumerate(lines, 1):
        pos = 0
        while True:
            if inside is None:
                m = OPEN.search(line, pos)
                if not m:
                    break
                inside, pos = n, m.end()
            else:
                k = line.find("'", pos)
                if k < 0:
                    break
                if 0 < k < len(line) - 1 and line[k - 1].isalpha() and line[k + 1].isalpha():
                    print(f"{path}:{n}: apostrophe inside the quoted block from line {inside}: {line.strip()[:100]}")
                    bad += 1
                inside, pos = None, k + 1
    return bad


def main():
    files = sys.argv[1:] or sorted(
        glob.glob("system_files/usr/share/oni-blue/just/*.just")
        + glob.glob("system_files/usr/libexec/oni-blue/*")
        + glob.glob("installer/files/usr/libexec/oni-blue/*"))
    bad = 0
    for p in files:
        try:
            with open(p, "rb") as f:
                if b"\0" in f.read(4096):
                    continue   # not a text file
        except (IsADirectoryError, PermissionError):
            continue
        bad += check(p)
    if bad:
        print(f"check-quotes: {bad} apostrophe(s) inside quoted shell blocks: reword them (can't -> cannot)")
        return 1
    print(f"check-quotes: OK ({len(files)} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
