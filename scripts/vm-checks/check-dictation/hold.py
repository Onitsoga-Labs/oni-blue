#!/usr/bin/env python3
"""Test VM only. Alt+Space through a real (uinput) keyboard, but Alt stays held for N
seconds after Space goes up (default 4), like a person who lets go slowly. The keyboard
stays plugged in for LINGER more seconds (default 8): when a keyboard goes away, Hyprland
refocuses the window under the mouse, which a person never sees mid-sentence. Run as root:
    python3 hold.py 4 8"""
import fcntl, os, struct, sys, time
UI_SET_EVBIT, UI_SET_KEYBIT, UI_DEV_CREATE, UI_DEV_DESTROY = 0x40045564, 0x40045565, 0x5501, 0x5502
EV_SYN, EV_KEY, ALT, SPACE = 0, 1, 56, 57
hold = float(sys.argv[1]) if len(sys.argv) > 1 else 4.0
linger = float(sys.argv[2]) if len(sys.argv) > 2 else 8.0
fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
for code in range(1, 128):   # a full keyboard, so libinput treats it as one
    fcntl.ioctl(fd, UI_SET_KEYBIT, code)
os.write(fd, struct.pack("80sHHHHi" + "i" * 256, b"oni-check-hold", 3, 0x1, 0x1, 1, 0, *[0] * 256))
fcntl.ioctl(fd, UI_DEV_CREATE)
time.sleep(1.0)
def ev(code, value):
    t = time.time()
    sec, usec = int(t), int((t % 1) * 1e6)
    os.write(fd, struct.pack("llHHi", sec, usec, EV_KEY, code, value))
    os.write(fd, struct.pack("llHHi", sec, usec, EV_SYN, 0, 0))
    time.sleep(0.03)
ev(ALT, 1); ev(SPACE, 1); ev(SPACE, 0)
time.sleep(hold)
ev(ALT, 0)
time.sleep(linger)
fcntl.ioctl(fd, UI_DEV_DESTROY)
os.close(fd)
