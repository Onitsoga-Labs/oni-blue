#!/bin/bash
# Test VM only (account oni/oni). Saved passwords (owner, 2026-12-07): the keyring follows
# password changes, the Security app's Saved passwords page and its helper fix one on an
# older password, and pick who answers ssh. docs/MAINTAINING.md -> Saved passwords.
# Run by scripts/vm-checks/run.sh passwords, or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-passwords.sh
# Writes /mnt/oniout/check-passwords.txt and pw-*.png. It starts oni's keyring over (the
# old one is renamed, not deleted) and leaves it open with "oni", SSH on the keyring.
O=/mnt/oniout
exec > $O/check-passwords.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni USER=oni "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/pw-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
H=/usr/libexec/oni-blue/passwords
KR=/var/home/oni/.local/share/keyrings
pw() { as $H "$@"; }                                   # the helper as oni
with() { printf '%s\n' "$@" | as $H "${CMD[@]}"; }     # secrets on stdin, one per line
st() { pw status | jq -r "$1"; }
lock() { as gdbus call --session --dest org.freedesktop.secrets --object-path /org/freedesktop/secrets \
            --method org.freedesktop.Secret.Service.Lock "['/org/freedesktop/secrets/collection/login']"; }
item() { as secret-tool lookup oni-check "$1"; }
wins() { as hyprctl clients -j | jq '[.[] | select(.title == "Security" and (.class | startswith("com.onitsoga.OniBlue.")))]'; }
since=$(date '+%Y-%m-%d %H:%M:%S')

ok "helper installed"                 "test -x $H"
ok "passwd re-keys it (pam_oo7)"      "grep -B1 -m1 '^password.*substack.*postlogin' /etc/pam.d/passwd | grep -q 'pam_oo7.so'"
ok "login notice enabled"             "test -L /etc/systemd/user/graphical-session.target.wants/oni-passwords-check.service"
ok "ssh choice applied at login, after gcr's own line" "as systemctl --user cat gcr-ssh-agent.socket | grep -q 'passwords ssh-env' && as systemctl --user cat gcr-ssh-agent.socket | grep -q 'set-environment SSH_AUTH_SOCK=%t/gcr/ssh'"
ok "status: oo7-daemon holds it"      "test \"\$(st .service)\" = oo7-daemon"
ok "status lists 5 managers"          "test \"\$(st '.managers | length')\" = 5"

# Command lines for apps and AI agents: on PATH in a login shell and for apps started from
# the desktop (systemd's environment), the wrappers last, and what status says about them
ok "login shell: rbw pass gopass lpass secret-tool" "as bash -lc 'command -v rbw pass gopass lpass secret-tool'"
ok "login shell: wrappers on PATH, last" "as bash -lc 'case \$PATH in *:/usr/libexec/oni-blue/bin) command -v bw keepassxc-cli ;; *) false ;; esac'"
ok "desktop apps get the wrappers too" "as systemctl --user show-environment | grep -q '^PATH=.*:/usr/libexec/oni-blue/bin'"
if as flatpak info com.bitwarden.desktop >/dev/null 2>&1; then
    ok "bw runs from the Bitwarden app"  "as bash -lc 'bw --version'"
    ok "status: bw ready"                "test \"\$(st '.clis.bw')\" = true"
else
    ok "bw without the app: a hint, 127" "as bash -lc 'bw --version' >/tmp/bw.out 2>&1; test \$? = 127 && grep -q 'Bitwarden app' /tmp/bw.out"
    ok "status: bw not ready"            "test \"\$(st '.clis.bw')\" = false"
fi
ok "status: rbw, pass, gopass, lpass, secret-tool ready" "pw status | jq -e '.clis.rbw and .clis.pass and .clis.gopass and .clis.lpass and .clis[\"secret-tool\"]'"
ok "git: tokens in the keyring, LFS on" "test \"\$(git config --system credential.helper)\" = libsecret && git config --system filter.lfs.process | grep -q git-lfs"
ok "Bitwarden's polkit action"       "pkaction --action-id com.bitwarden.Bitwarden.unlock"

# A known start: a new keyring that opens with oni's login password, with one item in it
aside() { ls $KR/v1/login.keyring.before-start-over-* $KR/login.keyring.before-start-over-* 2>/dev/null | wc -l; }
had=$(ls $KR/v1/login.keyring $KR/login.keyring 2>/dev/null | wc -l); before=$(aside)
CMD=(start-over)
ok "start over: wrong login password refused" "test \"\$(with nope | jq -r .why)\" = login"
ok "start over with the login password" "with oni | jq -e .ok"
[ "$had" -gt 0 ] && ok "old keyring kept aside, renamed" "test \$(aside) -gt $before"
as secret-tool store --label=check oni-check probe <<< "kept"
ok "an item saves; the file is there" "test -s $KR/v1/login.keyring && test \"\$(item probe)\" = kept"
ok "status: open"                     "test \"\$(st .login)\" = open"

lock
ok "locked"                           "test \"\$(st .login)\" = locked"
CMD=(unlock)
ok "unlock: wrong password refused"   "test \"\$(with wrong | jq -r .why)\" = old"
ok "unlock with the login password"   "with oni | jq -e .ok && test \"\$(st .login)\" = open && test \"\$(item probe)\" = kept"

# What DMS's Users page leaves behind: the keyring on another password than the login's
CMD=(rekey)
ok "rekey to an older password"       "with oni old-pw | jq -e .ok"
lock; CMD=(unlock)
ok "the login password no longer opens it" "test \"\$(with oni | jq -r .why)\" = old"
CMD=(repair)
ok "repair: wrong login password refused" "test \"\$(with old-pw nope | jq -r .why)\" = login"
ok "repair: wrong old password refused" "test \"\$(with nope oni | jq -r .why)\" = old"
ok "repair"                           "with old-pw oni | jq -e .ok"
lock; CMD=(unlock)
ok "after repair the login password opens it, item kept" "with oni | jq -e .ok && test \"\$(item probe)\" = kept"

# oni-pin password (the Security app's Password page, ujust password): the keyring follows.
# Only on a plain disk: an encrypted one wouldn't take "oni" back (too short)
if as /usr/libexec/oni-blue/oni-pin disk --json | jq -e '.encrypted == false' >/dev/null; then
    ok "oni-pin password: keyring follows" "printf 'oni\nOniCheck-4242\n' | as /usr/libexec/oni-blue/oni-pin password --json | jq -e '.ok and .keyring == \"ok\"'"
    lock; CMD=(unlock)
    ok "the new password opens it"     "with OniCheck-4242 | jq -e .ok"
    ok "oni-pin password back to oni"  "printf 'OniCheck-4242\noni\n' | as /usr/libexec/oni-blue/oni-pin password --json | jq -e '.ok and .keyring == \"ok\"'"
    lock
    ok "oni opens it again"            "with oni | jq -e .ok"
    # Open but on another password (DMS's Users page, then unlocked by hand): it follows anyway
    CMD=(rekey); with oni old-pw >/dev/null
    ok "keyring open on another password: it follows" "printf 'oni\nOniCheck-4242\n' | as /usr/libexec/oni-blue/oni-pin password --json | jq -e '.ok and .keyring == \"ok\"'"
    ok "and back"                      "printf 'OniCheck-4242\noni\n' | as /usr/libexec/oni-blue/oni-pin password --json | jq -e '.ok and .keyring == \"ok\"'"
    # Locked on another password: the change goes through, and says so
    CMD=(rekey); with oni old-pw >/dev/null; lock
    ok "keyring locked on another password: says old" "printf 'oni\nOniCheck-4242\n' | as /usr/libexec/oni-blue/oni-pin password --json | jq -e '.ok and .keyring == \"old\"'"
    printf 'OniCheck-4242\noni\n' | as /usr/libexec/oni-blue/oni-pin password --json >/dev/null
    CMD=(repair); with old-pw oni >/dev/null
    lock; CMD=(unlock)
    ok "back on oni: login password and keyring" "as sh -c \"printf 'oni\\0' | /usr/sbin/unix_chkpwd oni nullok\" && with oni | jq -e .ok"
else
    echo "SKIP  oni-pin password (the disk is encrypted: oni is too short to set back)"
fi

# The login notice: locked, no auto-login -> notify-send with Fix it, waiting
lock
printf '[default_session]\ncommand = "true"\n' > /tmp/greetd-none.toml
as env ONI_GREETD_CONFIG=/tmp/greetd-none.toml timeout 40 $H login-check & np=$!
sleep 13
ok "locked at login: a notice with Fix it" "pgrep -u oni -f 'notify-send.*fix=.*Your saved passwords are locked'"
shot notice 0.5
pkill -u oni -f 'notify-send.*Your saved passwords are locked'; wait $np 2>/dev/null
if [ "$(st .autologin)" = true ]; then
    ok "auto-login: no notice (locked is normal)" "as timeout 5 $H login-check"
fi
CMD=(unlock); with oni >/dev/null

# SSH keys: who answers ssh and git, for apps started from now on, and after a restart of the socket.
# The choice holds while its app is installed: a stand-in 1Password package, unless the VM has one
# (rm: a link left by a 1Password removed with rpm-ostree points nowhere and blocks mkdir)
fake=; [ -e /opt/1Password ] || { rm -f /opt/1Password; mkdir -p /opt/1Password && touch /opt/1Password/1password; fake=1; }
pw ssh-agent 1password >/dev/null
ok "ssh: 1Password chosen"            "as systemctl --user show-environment | grep -qx 'SSH_AUTH_SOCK=/var/home/oni/.1password/agent.sock' && grep -qx 1password /var/home/oni/.config/oni-blue/ssh-agent"
as systemctl --user restart gcr-ssh-agent.socket; sleep 1
ok "ssh: still 1Password after gcr's socket restarts" "as systemctl --user show-environment | grep -qx 'SSH_AUTH_SOCK=/var/home/oni/.1password/agent.sock'"
if [ -n "$fake" ]; then
    rm -rf /opt/1Password
    as systemctl --user restart gcr-ssh-agent.socket; sleep 1
    ok "ssh: the keyring's again once 1Password is gone" "as systemctl --user show-environment | grep -qx 'SSH_AUTH_SOCK=$R/gcr/ssh'"
fi
pw ssh-agent keyring >/dev/null
ok "ssh: back to the keyring"         "as systemctl --user show-environment | grep -qx 'SSH_AUTH_SOCK=$R/gcr/ssh' && test ! -e /var/home/oni/.config/oni-blue/ssh-agent"
ok "ssh: an unknown name refused"     "! pw ssh-agent nonsense"
# Why an agent isn't ready, said plainly (owner, 2026-12-08): off (no socket), closed (a
# socket nobody answers: the app isn't running), ok (it answers)
S1=/var/home/oni/.1password/agent.sock
as rm -f $S1
ok "ssh state: 1Password off (no socket)" "test \"\$(st '.sshState[\"1password\"]')\" = off && test \"\$(st '.sshReady[\"1password\"]')\" = false"
as mkdir -p /var/home/oni/.1password
as python3 -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()' $S1
ok "ssh state: 1Password closed (socket, nobody answers)" "test \"\$(st '.sshState[\"1password\"]')\" = closed"
as rm -f $S1
as python3 -c 'import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(); time.sleep(20)' $S1 &
sleep 1
ok "ssh state: 1Password ok (it answers)" "test \"\$(st '.sshState[\"1password\"]')\" = ok && test \"\$(st '.sshReady[\"1password\"]')\" = true"
ok "ssh state: the keyring answers"   "test \"\$(st .sshState.keyring)\" = ok"
wait; as rm -rf /var/home/oni/.1password
ok "ujust passwords status"           "as ujust passwords status | grep -q 'are open'"
ok "ujust passwords ssh keyring"      "as ujust passwords ssh keyring | grep -q 'keyring now'"

# The page
as systemd-run --user --collect --quiet --unit=oni-pw-app /usr/libexec/oni-blue/security-app passwords
sleep 4
ok "window open on Saved passwords"   "wins | jq -e 'length == 1'"
shot open 1
lock; as /usr/libexec/oni-blue/security-app passwords; sleep 1
ok "second launch: still one window"  "wins | jq -e 'length == 1'"
A=$(wins | jq -r '.[0].address'); as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$A\" }))" >/dev/null; sleep 2
as systemd-run --user --collect --quiet --unit=oni-pw-app2 /usr/libexec/oni-blue/security-app passwords
sleep 4
shot locked 1
A=$(wins | jq -r '.[0].address'); as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:$A\" }))" >/dev/null; sleep 2
ok "closed: nothing left running"     "! pgrep -u oni -f security-app/shell.qml"
CMD=(unlock); with oni >/dev/null
ok "no QML errors from the window"    "! journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-pw-app.service _SYSTEMD_USER_UNIT=oni-pw-app2.service --since '$since' | grep -v 'Failed to register with host portal\|MESA-EGL' | grep -i 'WARN\|ERROR\|TypeError\|ReferenceError'"
journalctl _UID=1000 _SYSTEMD_USER_UNIT=oni-pw-app.service _SYSTEMD_USER_UNIT=oni-pw-app2.service --since "$since" | grep -iv 'INFO' | head -20
echo "pass $P fail $F"
