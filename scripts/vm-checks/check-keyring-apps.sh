#!/bin/bash
# Test VM only (account oni/oni). The keyring with every app we set it up for (owner,
# 2026-12-08, after comparing with another desktop):
#   - auto-login opens the keyring with the password typed at start-up (a stand-in for
#     systemd-cryptsetup's cached password: no key, a wrong one, "cryptsetup", "tpm2-pin");
#   - 1Password locks when DMS locks the screen (a stand-in 1password that writes down
#     what it's asked; the real app needs an account);
#   - Chromium and Chrome from Flathub, with no flag, keep cookies under the keyring's key;
#   - Claude Desktop and Signal pick the keyring in Electron's older code, Slack gets its
#     variable (it picks only at sign-in), Discord and Bitwarden say what they pick (we
#     leave them alone), KeePassXC starts.
# Signal's key move and VS Code: check-electron-keyring.sh. docs/MAINTAINING.md -> Saved passwords.
# Run by scripts/vm-checks/run.sh keyring-apps, or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-keyring-apps.sh
# Installs Chromium, Chrome, Discord, Bitwarden and KeePassXC from Flathub (system) and
# Claude Desktop (ai-tools), and leaves them. Files in check-keyring-apps/ replace the
# image's through a temporary /usr overlay. Writes /mnt/oniout/check-keyring-apps.txt.
O=/mnt/oniout
exec > $O/check-keyring-apps.txt 2>&1
R=/run/user/1000
H=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H USER=oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
wait_for() { local i; for i in $(seq 1 "$1"); do eval "$2" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
D=$O/check-keyring-apps
if [ -d $D ]; then
    echo "NOTE  using files from $D, not the image's (delete it when done)"
    ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1
    [ -f $D/oni-keyring-open ] && install -m644 $D/oni-keyring-open /usr/lib/pam.d/
    [ -f $D/autologin-keyring ] && install -m755 $D/autologin-keyring /usr/libexec/oni-blue/
    [ -f $D/oni-autologin-keyring.service ] && install -m644 $D/oni-autologin-keyring.service /usr/lib/systemd/system/
    [ -f $D/lock-1password ] && install -m755 $D/lock-1password /usr/libexec/oni-blue/
    [ -f $D/oni-1password-lock.service ] && install -m644 $D/oni-1password-lock.service /usr/lib/systemd/user/
    systemctl daemon-reload; as systemctl --user daemon-reload
fi
st() { as /usr/libexec/oni-blue/passwords status | jq -r .login; }
lock_keyring() { as gdbus call --session --dest org.freedesktop.secrets --object-path /org/freedesktop/secrets \
    --method org.freedesktop.Secret.Service.Lock "['/org/freedesktop/secrets/collection/login']" >/dev/null; }

echo "== Auto-login opens the keyring with the start-up password"
ok "the service is on" "systemctl is-enabled oni-autologin-keyring.service"
ok "this VM logs oni in by itself" "grep -A2 '^\[initial_session\]' /etc/greetd/config.toml | grep -q 'user = \"oni\"'"
# startup KEYNAME PASSWORD: what systemd-cryptsetup leaves in root's keyring, then the service.
# Linking root's keyring into ours lets this take the test key out again.
keyctl link @u @s >/dev/null 2>&1
startup() {
    local k; k=$(printf '%s' "$2" | keyctl padd user "$1" @u); keyctl timeout "$k" 60 >/dev/null 2>&1
    systemctl start oni-autologin-keyring.service; sleep 4; keyctl unlink "$k" @u >/dev/null 2>&1
}
lock_keyring
ok "locked to begin with" "test \"\$(st)\" = locked"
systemctl start oni-autologin-keyring.service; sleep 3
ok "no start-up password: it stays locked" "test \"\$(st)\" = locked"
startup cryptsetup nope
ok "not oni's password: it stays locked" "test \"\$(st)\" = locked"
startup cryptsetup oni
ok "the disk password opens it" "test \"\$(st)\" = open"
lock_keyring
startup tpm2-pin oni
ok "the password through the chip opens it" "test \"\$(st)\" = open"
ok "it said so in the journal" "journalctl -b -u oni-autologin-keyring -o cat | grep -q \"handed the start-up password to oni's keyring\""

echo "== 1Password locks when the screen locks"
unlock_usr() { ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1; }
if [ -e /usr/bin/1password ] || [ -e /opt/1Password/1password ]; then
    echo "NOTE  1Password is installed here: skipped (the stand-in would replace it)"
else
    unlock_usr
    printf '#!/bin/sh\necho "$*" >> /tmp/op-calls\n' > /usr/bin/1password; chmod 755 /usr/bin/1password
    rm -f /tmp/op-calls; mkdir -p /tmp/op; cp /usr/bin/sleep /tmp/op/1password
    as systemctl --user start oni-1password-lock.service
    ok "the watcher runs once 1Password is there" "wait_for 10 'as systemctl --user is-active oni-1password-lock.service'"
    sleep 2
    # Always on where 1Password is installed: its memory (board rule)
    echo "INFO  the watcher's memory: $(as systemctl --user show -p MemoryCurrent --value oni-1password-lock.service | awk '{printf "%.1f MB", $1/1048576}')"
    as dms ipc call lock lock >/dev/null; sleep 4
    ok "DMS's lock sets LockedHint" "loginctl show-session \$(loginctl list-sessions --no-legend | awk '\$3==\"oni\" && \$4==\"seat0\" {print \$1}') -p LockedHint | grep -qx LockedHint=yes"
    ok "1Password not running: it isn't started" "test ! -s /tmp/op-calls"
    as dms ipc call lock unlock >/dev/null; sleep 2
    as systemd-run --user --quiet --collect --unit=oni-check-op /tmp/op/1password 300; sleep 1
    as dms ipc call lock lock >/dev/null
    ok "1Password running: the lock reaches it (--lock)" "wait_for 8 'grep -qx -- --lock /tmp/op-calls'"
    as dms ipc call lock unlock >/dev/null; sleep 2
    as systemctl --user stop oni-check-op oni-1password-lock.service
    rm -f /usr/bin/1password
fi

# Everything below needs the keyring open (a headless app can't answer its prompt)
printf 'oni\n' | as /usr/libexec/oni-blue/passwords unlock >/dev/null
run_app() { as systemd-run --user --quiet --collect flatpak run "$@" >/dev/null 2>&1; }
running() { as flatpak ps --columns=application | grep -qx "$1"; }
kill_app() { as flatpak kill "$1" >/dev/null 2>&1; wait_for 15 "! running $1"; }
need() { flatpak info "$1" >/dev/null 2>&1 || timeout 1500 flatpak install -y --noninteractive --system flathub "$1" >/dev/null 2>&1; }
# Electron's older code (an app's own sign-ins) logs its pick at --v=1:
# "Selected backend for OSCrypt: GNOME_LIBSECRET" or BASIC_TEXT
backend() { grep -o 'Selected backend for OSCrypt: [A-Z_]*' "$1" | tail -1 | awk '{print $NF}'; }

echo "== Browsers: no flag, cookies under the keyring's key"
cat > /tmp/cookie-srv.py <<'PY'
import http.server
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header('Set-Cookie', 'onicheck=kept; Max-Age=86400; Path=/')
        self.end_headers(); self.wfile.write(b'<p>ok</p>')
    def log_message(self, *a): pass
http.server.HTTPServer(('127.0.0.1', 8765), H).serve_forever()
PY
python3 /tmp/cookie-srv.py & srv=$!; sleep 1
for B in org.chromium.Chromium:chromium com.google.Chrome:chrome; do
    APP=${B%%:*}; FL=$H/.var/app/$APP/config/${B##*:}-flags.conf
    need $APP
    ok "$APP installed" "flatpak info $APP"
    as rm -f "$FL"   # ONI-299's line, if this VM still has it
    UD=$H/.var/app/$APP/data/oni-keyring-check; as rm -rf $UD
    kill_app $APP
    as timeout 90 flatpak run $APP --headless=new --user-data-dir=$UD --dump-dom http://127.0.0.1:8765/ >/dev/null 2>&1
    # v10: the fixed "basic" key; v11: a key kept in the keyring
    ok "$APP: the cookie is under the keyring's key (v11)" \
        "test \"\$(sqlite3 \"file:$UD/Default/Cookies?immutable=1\" \"select substr(hex(encrypted_value),1,6) from cookies where name='onicheck'\")\" = 763131"
    as rm -rf $UD
done
kill $srv 2>/dev/null

echo "== Claude Desktop (AI Tools)"
CD=$H/.local/bin/claude-desktop
[ -x $CD ] || as timeout 900 /usr/libexec/oni-blue/ai-tools install claude-desktop >/dev/null 2>&1
ok "Claude Desktop installed" "test -x $CD"
ok "its launcher passes the keyring" "grep -q -- '--password-store=gnome-libsecret' $CD"
pkill -u oni -f 'claude-desktop/current/' ; sleep 2
as systemd-run --user --quiet --collect --unit=oni-check-claude sh -c "$CD --enable-logging=stderr --v=1 > /tmp/claude-desktop.log 2>&1"
wait_for 60 "grep -q 'Selected backend for OSCrypt' /tmp/claude-desktop.log"
echo "INFO  Claude Desktop picked: $(backend /tmp/claude-desktop.log)"
ok "Claude Desktop keeps its sign-in in the keyring" "test \"\$(backend /tmp/claude-desktop.log)\" = GNOME_LIBSECRET"
as systemctl --user stop oni-check-claude >/dev/null 2>&1; pkill -u oni -f 'claude-desktop/current/'

# APP SECONDS: start it with Electron's log, then what it picked (or "nothing logged")
electron() {
    local app=$1 log=/tmp/$1.log
    kill_app $app; rm -f $log
    as systemd-run --user --quiet --collect --unit=oni-check-$app sh -c "flatpak run $app --enable-logging=stderr --v=1 > $log 2>&1"
    wait_for "$2" "grep -q 'Selected backend for OSCrypt' $log"
    sleep 3
}
for A in com.slack.Slack org.signal.Signal; do
    echo "== $A (its Flatpak override)"
    need $A
    as /usr/libexec/oni-blue/electron-keyring >/dev/null
    ok "$A gets its variable" "as flatpak run --command=printenv $A | grep -qE '^(SIGNAL_PASSWORD_STORE=gnome-libsecret|GNOME_DESKTOP_SESSION_ID=this-is-deprecated)\$'"
    electron $A 60
    b=$(backend /tmp/$A.log)
    if [ -n "$b" ]; then
        echo "INFO  $A picked: $b"
        ok "$A keeps its own sign-ins in the keyring" "test $b = GNOME_LIBSECRET"
    else
        # Slack asks only when you sign in; Signal runs the same Electron (45)
        echo "NOTE  $A picks only at sign-in (nothing logged without an account)"
    fi
    ok "$A still runs" "running $A"
    kill_app $A
done

echo "== Discord, Bitwarden and KeePassXC (left alone)"
for A in com.discordapp.Discord com.bitwarden.desktop org.keepassxc.KeePassXC; do
    need $A
    ok "$A installed" "flatpak info $A"
    ok "electron-keyring leaves $A alone" "! as /usr/libexec/oni-blue/electron-keyring --list | grep -q '^$A'"
    if [ $A = org.keepassxc.KeePassXC ]; then
        # Qt, not Electron: it refuses Electron's log flags
        kill_app $A; run_app $A; wait_for 30 "running $A"; sleep 5
    else
        electron $A 30
        b=$(backend /tmp/$A.log)
        echo "INFO  $A picked: ${b:-nothing logged}"
    fi
    ok "$A starts and keeps running" "running $A"
    kill_app $A
done
ok "Discord may not reach the keyring (so we don't point it there)" \
    "! flatpak info --show-permissions com.discordapp.Discord | grep -q 'org.freedesktop.secrets'"
ok "Bitwarden may (its own keyring use)" "flatpak info --show-permissions com.bitwarden.desktop | grep -q 'org.freedesktop.secrets'"

echo "pass $P fail $F"
