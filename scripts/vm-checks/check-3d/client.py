#!/usr/bin/env python3
"""Test VM only. A 3D app's side of spacenavd: connect to its socket the way libspnav does
and print the first event (spacenavd's first protocol: eight ints, type 0 is a move)."""
import socket, struct, sys

s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(8)
s.connect(sys.argv[1] if len(sys.argv) > 1 else "/run/spnav.sock")
data = b""
while len(data) < 32:
    chunk = s.recv(32 - len(data))
    if not chunk:
        break
    data += chunk
ev = struct.unpack("8i", data)
print("event", " ".join(map(str, ev)))
sys.exit(0 if ev[0] == 0 and any(ev[1:7]) else 1)
