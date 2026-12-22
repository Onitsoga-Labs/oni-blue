#!/usr/bin/python3 -I
"""Test VM only. A Wayland window that asks for a title bar, then goes away without
closing anything, like an app that's killed. Its toplevel has a lower object number than
its surface, so the compositor frees the toplevel first and draws the window's closing
picture after. That order crashed Hyprland in our title bars (2026-12-22). No library: the
few requests it needs, written by hand.  rudeclose.py [SECONDS]
"""
import os
import socket
import struct
import sys
import time

W, H = 400, 300
s = socket.socket(socket.AF_UNIX)
s.connect(os.path.join(os.environ['XDG_RUNTIME_DIR'], os.environ['WAYLAND_DISPLAY']))
s.settimeout(5)
buf, names, serial = b'', {}, None
REG, COMP, SHM, WM, DECO, LOW, SURF, XSURF, POOL, BUF, TDECO, SYNC = 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 10, 13


def text(t):
    b = t.encode() + b'\0'
    return struct.pack('=I', len(b)) + b + b'\0' * (-len(b) % 4)


def send(obj, op, *args, fd=None):
    body = b''.join(a if isinstance(a, bytes) else struct.pack('=i', a) for a in args)
    m = struct.pack('=II', obj, (8 + len(body)) << 16 | op) + body
    socket.send_fds(s, [m], [fd]) if fd is not None else s.sendall(m)


def read(until, limit=5):
    """Handle events until until() is true."""
    global buf, serial
    end = time.time() + limit
    while not until():
        if time.time() > end:
            return False
        s.settimeout(max(0.05, end - time.time()))
        try:
            d = s.recv(65536)
        except socket.timeout:
            continue
        if not d:
            sys.exit('the compositor went away')
        buf += d
        while len(buf) >= 8:
            obj, w = struct.unpack_from('=II', buf)
            if len(buf) < w >> 16:
                break
            op, body, buf = w & 0xffff, buf[8:w >> 16], buf[w >> 16:]
            if obj == 1 and op == 0:
                sys.exit(f'protocol error: {body!r}')
            if obj == REG and op == 0:
                name, n = struct.unpack_from('=II', body)
                names[body[8:8 + n - 1].decode()] = name
            elif obj == WM and op == 0:
                send(WM, 3, body)
            elif obj == XSURF and op == 0:
                serial = body
                send(XSURF, 4, body)
    return True


send(1, 1, REG)
want = {'wl_compositor': (COMP, 4), 'wl_shm': (SHM, 1), 'xdg_wm_base': (WM, 1), 'zxdg_decoration_manager_v1': (DECO, 1)}
read(lambda: all(n in names for n in want)) or sys.exit('no xdg-decoration here')
for n, (i, v) in want.items():
    send(REG, 0, names[n], text(n), v, i)
send(COMP, 1, LOW)                     # a region takes the low number, then gives it back
send(LOW, 0)
send(COMP, 0, SURF)
send(WM, 2, XSURF, SURF)
send(XSURF, 1, LOW)                    # the toplevel: a lower number than its surface
send(LOW, 2, text('Rude close'))
send(LOW, 3, text('oni-rudeclose'))
send(DECO, 1, TDECO, LOW)
send(TDECO, 1, 2)                      # server-side: a title bar from us
send(SURF, 6)
read(lambda: serial) or sys.exit('never configured')
fd = os.memfd_create('px')
os.write(fd, b'\x40\x80\xc0\xff' * (W * H))
send(SHM, 0, POOL, W * H * 4, fd=fd)
send(POOL, 0, BUF, 0, W, H, W * 4, 1)
send(SURF, 1, BUF, 0, 0)
send(SURF, 2, 0, 0, W, H)
send(SURF, 6)
read(lambda: False, float(sys.argv[1]) if len(sys.argv) > 1 else 1.5)
print('gone', flush=True)
os._exit(0)                            # no destroy requests: the compositor cleans up
