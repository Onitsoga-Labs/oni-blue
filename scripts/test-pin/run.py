#!/usr/bin/python3 -I
"""Offline test of the PIN login's PAM files (ONI-192), inside the OS image. No VM.

Runs the real /usr/lib/pam.d/oni-greetd (login screen) and /etc/pam.d/dankshell (lock
screen) with libpam, the real oni-pin and a stand-in for oni-pin.socket (systemd's
Accept=yes: one `oni-pin serve <n>-<inode>-<pid>_<id>-<uid>` per question, as systemd 262
names it; uid from SO_PEERCRED).
Started by scripts/test-pin/run.sh in a container (root, keyctl allowed).
Ends with "failed 0".
"""
import ctypes
import ctypes.util
import os
import runpy
import socket
import struct
import subprocess
import sys
import threading
import time

PIN_TOOL = "/usr/libexec/oni-blue/oni-pin"
USER, PASSWORD, PIN = "ada", "correct horse", "2468"
passed = failed = 0


def check(what, ok):
    global passed, failed
    print(("  PASS " if ok else "  FAIL ") + what)
    if ok:
        passed += 1
    else:
        failed += 1


# ---- oni-pin.socket, as systemd runs it ----------------------------------------------
def socket_unit():
    try:
        os.unlink("/run/greetd-oni-pin.sock")
    except FileNotFoundError:
        pass
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind("/run/greetd-oni-pin.sock")
    os.chmod("/run/greetd-oni-pin.sock", 0o666)
    srv.listen(8)
    n = 0
    while True:
        c, _ = srv.accept()
        pid, uid, _gid = struct.unpack("3i", c.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
        subprocess.Popen(["python3", "-I", PIN_TOOL, "serve", f"{n}-{4096 + n}-{pid}_{n + 7}-{uid}"], stdin=c.fileno(), stdout=c.fileno())
        c.close()
        n += 1


# ---- libpam --------------------------------------------------------------------------
pam = ctypes.CDLL(ctypes.util.find_library("pam"))


class Msg(ctypes.Structure):
    _fields_ = [("style", ctypes.c_int), ("msg", ctypes.c_char_p)]


class Resp(ctypes.Structure):
    _fields_ = [("resp", ctypes.c_char_p), ("retcode", ctypes.c_int)]


CONV = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int, ctypes.POINTER(ctypes.POINTER(Msg)),
                        ctypes.POINTER(ctypes.POINTER(Resp)), ctypes.c_void_p)


class Conv(ctypes.Structure):
    _fields_ = [("conv", CONV), ("appdata", ctypes.c_void_p)]


libc = ctypes.CDLL(None)
libc.calloc.restype = ctypes.c_void_p
libc.strdup.restype = ctypes.c_void_p
libc.strdup.argtypes = [ctypes.c_char_p]
pam.pam_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.POINTER(Conv), ctypes.POINTER(ctypes.c_void_p)]
pam.pam_authenticate.argtypes = [ctypes.c_void_p, ctypes.c_int]
pam.pam_acct_mgmt.argtypes = [ctypes.c_void_p, ctypes.c_int]
pam.pam_end.argtypes = [ctypes.c_void_p, ctypes.c_int]
pam.pam_get_item.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.POINTER(ctypes.c_void_p)]
PAM_AUTHTOK = 6


def login(service, typed, auth=True):
    """One attempt: (result, prompts asked, info lines shown, authtok at the end).
    Like greetd: authenticate, account, then setcred. auth=False is greetd starting a
    session with no password check (the greeter itself, automatic login)."""
    prompts, infos = [], []

    def conv(n, msgs, resp, _):
        arr = libc.calloc(n, ctypes.sizeof(Resp))
        rs = ctypes.cast(arr, ctypes.POINTER(Resp))
        for i in range(n):
            m = msgs[i].contents
            if m.style in (1, 2):   # PAM_PROMPT_ECHO_OFF / ON
                prompts.append(m.msg.decode())
                rs[i].resp = ctypes.cast(libc.strdup(typed.encode()), ctypes.c_char_p)
            else:
                infos.append(m.msg.decode())
        resp[0] = rs
        return 0
    c = Conv(CONV(conv), None)
    h = ctypes.c_void_p()
    pam.pam_start(service.encode(), USER.encode(), ctypes.byref(c), ctypes.byref(h))
    r = pam.pam_authenticate(h, 0) if auth else 0
    if r == 0:
        r = pam.pam_acct_mgmt(h, 0)
    if r == 0:
        r = pam.pam_setcred(h, 0x2)   # PAM_ESTABLISH_CRED; greetd stops on anything but success
    tok = ctypes.c_void_p()
    pam.pam_get_item(h, PAM_AUTHTOK, ctypes.byref(tok))
    authtok = ctypes.cast(tok, ctypes.c_char_p).value.decode() if tok.value else None
    pam.pam_end(h, r)
    return r, prompts, infos, authtok


def main():
    threading.Thread(target=socket_unit, daemon=True).start()
    time.sleep(0.5)
    tool = runpy.run_path(PIN_TOOL, run_name="probe")
    subprocess.run(["useradd", "-m", USER], check=True)
    subprocess.run(["chpasswd"], input=f"{USER}:{PASSWORD}\n", text=True, check=True)
    # root's user keyring reachable, as KeyringMode=shared gives the services
    subprocess.run(["keyctl", "link", "@u", "@s"], check=True, capture_output=True)

    for svc in ("oni-greetd", "dankshell"):
        print(f"== {svc}: no PIN for this account")
        tool["close_window"](USER) if os.path.isdir("/run/oni-pin") else None
        try:
            os.remove(f"/var/lib/oni-blue/pin/{USER}")
        except FileNotFoundError:
            pass
        r, p, i, _ = login(svc, PASSWORD)
        check("the password logs in, one prompt", r == 0 and len(p) == 1)
        r, p, i, _ = login(svc, PIN)
        check("a PIN-looking guess is a wrong password", r != 0)
        if svc == "oni-greetd":   # the lock screen never starts a session
            check("no password check (greeter, automatic login) starts", login(svc, "", auth=False)[0] == 0)

        print(f"== {svc}: PIN on, window closed")
        tool["save_record"](USER, {"hash": tool["make_hash"](PIN), "hours": 72})
        r, p, i, _ = login(svc, PIN)
        check("the PIN alone doesn't log in", r != 0)
        check("...and says to type the password", any("password" in x for x in i))
        r, p, i, tok = login(svc, PASSWORD)
        check("the password logs in, one prompt", r == 0 and len(p) == 1)
        check("...and starts the PIN's time", tool["window"](USER)["until"] > time.time() + 70 * 3600)

        if svc == "oni-greetd":
            check("no password check, PIN on: starts", login(svc, "", auth=False)[0] == 0)

        print(f"== {svc}: PIN works now")
        r, p, i, tok = login(svc, PIN)
        check("the PIN logs in, one prompt", r == 0 and len(p) == 1)
        if svc == "oni-greetd":
            # Applications can't read PAM_AUTHTOK: a copy of the file whose pam_oo7 line
            # writes down what pam_oo7 would get
            with open("/usr/lib/pam.d/oni-greetd") as f:
                probe = f.read()
            assert "-auth    optional                    pam_oo7.so" in probe
            probe = probe.replace("-auth    optional                    pam_oo7.so",
                                  "auth optional pam_exec.so expose_authtok /run/dump-authtok")
            with open("/run/dump-authtok", "w") as f:   # PAM splits arguments on spaces: a script
                f.write("#!/bin/sh\ncat > /run/authtok\n")
            os.chmod("/run/dump-authtok", 0o755)
            with open("/etc/pam.d/oni-greetd-probe", "w") as f:
                f.write(probe)
            r, p, i, _ = login("oni-greetd-probe", PIN)
            with open("/run/authtok", "rb") as f:
                got = f.read().rstrip(b"\0").decode()
            check("...and the password store gets the real password", r == 0 and got == PASSWORD)
        r, p, i, _ = login(svc, PASSWORD)
        check("the full password still logs in", r == 0)
        r, p, i, _ = login(svc, "nope nope")
        check("a wrong password fails", r != 0)
        for n in range(4):
            login(svc, "0000")
        r, p, i, _ = login(svc, PIN)
        check("4 wrong PINs: the right one still works", r == 0)
        for n in range(5):
            r, p, i, _ = login(svc, "0000")
        check("5 wrong PINs: told to type the password", any("Too many" in x for x in i))
        r, p, i, _ = login(svc, PIN)
        check("...then the right PIN doesn't work", r != 0)
        r, p, i, _ = login(svc, PASSWORD)
        check("...the password does, and the PIN works again", r == 0 and login(svc, PIN)[0] == 0)

        print(f"== {svc}: oni-pin broken: the password still works")
        os.rename("/run/greetd-oni-pin.sock", "/run/greetd-oni-pin.sock.off")
        r, p, i, _ = login(svc, PASSWORD)
        check("no PIN service: the password logs in", r == 0)
        r, p, i, _ = login(svc, PIN)
        check("no PIN service: the PIN doesn't", r != 0)
        os.rename("/run/greetd-oni-pin.sock.off", "/run/greetd-oni-pin.sock")
        tool["close_window"](USER)

    # The login screen's fingerprint (ONI-203). A copy of the real file with a stand-in for
    # pam_fprintd (no reader here): /run/finger-result says match (0) or not (1), and
    # /run/finger-calls counts the tries. Its pam_oo7 line writes down what pam_oo7 gets.
    print("== oni-greetd: fingerprint")
    with open("/usr/lib/pam.d/oni-greetd") as f:
        real = f.read()
    FP = "pam_fprintd.so max-tries=2 timeout=10"
    OO7 = "-auth    optional                    pam_oo7.so"
    assert real.count(FP) == 1 and real.count(OO7) == 1
    dump = "auth optional pam_exec.so expose_authtok /run/dump-authtok"
    with open("/run/fake-finger", "w") as f:
        f.write("#!/bin/sh\necho try >> /run/finger-calls\nexit $(cat /run/finger-result)\n")
    os.chmod("/run/fake-finger", 0o755)
    for name, line in (("oni-greetd-fp", "pam_exec.so quiet /run/fake-finger"), ("oni-greetd-nofp", "pam_not_there.so")):
        with open(f"/etc/pam.d/{name}", "w") as f:
            f.write(real.replace(FP, line).replace(OO7, dump))

    def finger(result):
        with open("/run/finger-result", "w") as f:
            f.write(str(result))
        open("/run/finger-calls", "w").close()

    def tries():
        return len(open("/run/finger-calls").read().split())

    def got():
        try:
            with open("/run/authtok", "rb") as f:
                return f.read().rstrip(b"\0").decode()
        finally:
            os.remove("/run/authtok") if os.path.exists("/run/authtok") else None

    def switch(on):   # DMS Settings -> Greeter -> fingerprint
        with open("/usr/lib/pam.d/greetd") as f:
            fedora = f.read()
        with open("/etc/pam.d/greetd", "w") as f:
            f.write(("auth sufficient pam_fprintd.so max-tries=2 timeout=10\n" if on else "") + fedora)

    login("oni-greetd", PASSWORD)   # the PIN works now
    switch(False)
    finger(0)
    r, p, i, _ = login("oni-greetd-fp", PIN)
    check("switch off: no finger asked, the PIN logs in", r == 0 and len(p) == 1 and tries() == 0)
    switch(True)
    finger(0)
    r, p, i, _ = login("oni-greetd-fp", "")
    check("switch on: a right finger logs in, no box", r == 0 and len(p) == 0 and tries() == 1)
    check("...and the password store gets the real password", got() == PASSWORD)
    finger(1)
    r, p, i, _ = login("oni-greetd-fp", PIN)
    check("a wrong finger: the PIN box, and the PIN logs in", r == 0 and len(p) == 1)
    r, p, i, _ = login("oni-greetd-fp", "")
    check("a wrong finger and nothing typed: no login", r != 0)
    r, p, i, _ = login("oni-greetd-nofp", "")
    check("pam_fprintd missing: no login without the PIN", r != 0)
    r, p, i, _ = login("oni-greetd-nofp", PIN)
    check("pam_fprintd missing: the PIN still logs in", r == 0)
    t = time.time()
    r, p, i, _ = login("oni-greetd", PIN)
    check("the real file, no fingerprint service: the PIN logs in", r == 0 and len(p) == 1 and time.time() - t < 15)
    tool["close_window"](USER)
    finger(0)
    r, p, i, _ = login("oni-greetd-fp", "")
    check("window closed: a finger isn't asked and doesn't log in", r != 0 and tries() == 0)
    r, p, i, _ = login("oni-greetd-fp", PASSWORD)
    check("window closed: the password logs in", r == 0)
    asker = subprocess.run(["runuser", "-u", USER, "--", "python3", "-I", "-c",
                            "import json,socket; s=socket.socket(socket.AF_UNIX); s.connect('/run/greetd-oni-pin.sock');"
                            "s.sendall(json.dumps({'op': 'finger', 'user': '" + USER + "'}).encode() + b'\\n');"
                            "print(s.recv(65536).decode())"], capture_output=True, text=True)
    check("a person can't ask for the password with 'finger'", '"ok": false' in asker.stdout and "password" not in asker.stdout)
    os.remove("/etc/pam.d/greetd")
    tool["close_window"](USER)

    # sudo (ours): a key or fingerprint first, then the password. Nothing added here
    # (no u2f_keys, no fprintd): it must go straight to the password, quickly
    print("== sudo: no key, no fingerprint")
    t = time.time()
    r, p, i, _ = login("sudo", PASSWORD)
    check("the password works", r == 0)
    check("...without waiting for a finger or key", time.time() - t < 8)
    check("a wrong password doesn't", login("sudo", "wrong")[0] != 0)
    check("an empty one doesn't (no key is no free pass)", login("sudo", "")[0] != 0)

    print(f"passed {passed}, failed {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
