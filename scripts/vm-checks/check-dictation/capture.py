#!/usr/bin/env python3
"""Test VM only. Runs in a Ghostty window: saves every key the window gets to a file,
so check-dictation.sh can read what Voxtype typed into a terminal."""
import os, sys, termios, tty
out = sys.argv[1]
print("oni-dict-term: waiting for typing", flush=True)
tty.setraw(0)
try:
    with open(out, "ab", buffering=0) as f:
        while True:
            b = os.read(0, 1024)
            if not b or b"\x03" in b:
                break
            f.write(b)
finally:
    termios.tcsetattr(0, termios.TCSADRAIN, termios.tcgetattr(0))
