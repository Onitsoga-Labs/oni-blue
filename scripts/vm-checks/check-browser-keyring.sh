#!/bin/bash
# Test VM only (account oni/oni). Chromium from Flathub keeps saved passwords and cookies in
# the keyring (owner, 2026-12-07): installing it adds --password-store=gnome-libsecret to
# its flags file by itself, the browser then uses the keyring, and cookies saved before
# (under "basic") still open. docs/MAINTAINING.md -> Saved passwords.
# Run by scripts/vm-checks/run.sh browser-keyring, or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-browser-keyring.sh
# Installs org.chromium.Chromium (system, from Flathub; about 1 GB with its runtime) and
# leaves it installed. Writes /mnt/oniout/check-browser-keyring.txt.
O=/mnt/oniout
exec > $O/check-browser-keyring.txt 2>&1
R=/run/user/1000
as() { sudo -u oni XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni USER=oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
APP=org.chromium.Chromium
CONF=/var/home/oni/.var/app/$APP/config
FL=$CONF/chromium-flags.conf
UD=/var/home/oni/.var/app/$APP/data/oni-keyring-check

ok "units on for oni"                "as systemctl --user is-enabled oni-browser-keyring.service oni-browser-keyring.path"
ok "the path unit is watching"       "as systemctl --user is-active oni-browser-keyring.path"

# The keyring open (auto-login leaves it locked; a headless browser can't answer a prompt)
printf 'oni\n' | as /usr/libexec/oni-blue/passwords unlock >/dev/null

# Install as Bazaar does (system), with no flags file yet. A rerun takes the app out first
# (its runtime stays), so the install itself is what adds the flag.
if flatpak info $APP >/dev/null 2>&1; then
    timeout 300 flatpak uninstall -y --noninteractive --system $APP >/dev/null 2>&1; sleep 3
fi
as rm -f "$FL"
timeout 1500 flatpak install -y --noninteractive --system flathub $APP >/dev/null 2>&1
ok "Chromium installed"              "flatpak info $APP"
for i in $(seq 1 20); do [ -s "$FL" ] && break; sleep 1; done
ok "installing it added the flag by itself" "grep -qx -- '--password-store=gnome-libsecret' $FL"
ok "browser-keyring --list says set" "as /usr/libexec/oni-blue/browser-keyring --list | grep -q \"^$APP.*set\$\""

# A small web server: /set gives a cookie, /echo writes down the cookies it gets back
cat > /tmp/cookie-srv.py <<'PY'
import http.server, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        if self.path.startswith('/set'):
            n = self.path.split('/set', 1)[1] or 'before'
            self.send_header('Set-Cookie', f'oni{n}=kept; Max-Age=86400; Path=/')
        with open('/tmp/cookie-srv.txt', 'a') as f:
            f.write(f"{self.path} {self.headers.get('Cookie', '')}\n")
        self.end_headers(); self.wfile.write(b'<p>ok</p>')
    def log_message(self, *a): pass
http.server.HTTPServer(('127.0.0.1', 8765), H).serve_forever()
PY
rm -f /tmp/cookie-srv.txt; python3 /tmp/cookie-srv.py & srv=$!; sleep 1
browse() { as timeout 90 flatpak run $APP --headless=new --user-data-dir=$UD --dump-dom "http://127.0.0.1:8765/$1" >/dev/null 2>&1; }
# Chromium's log didn't name the backend at --v=1 (2026-12-07), so the cookie's prefix
# tells: v10 is the fixed "basic" key, v11 a key kept in the keyring.
prefix() { sqlite3 "file:$UD/Default/Cookies?immutable=1" "select substr(hex(encrypted_value),1,6) from cookies where name='$1'"; }

# 1. As before this change: "basic" (the person's own line, which browser-keyring leaves alone)
as rm -rf $UD; as sh -c "printf -- '--password-store=basic\n' > $FL"
as /usr/libexec/oni-blue/browser-keyring
ok "a person's own password-store line stays" "test \"\$(cat $FL)\" = --password-store=basic"
browse set
ok "basic: the cookie is saved under the fixed key (v10)" "test \"\$(prefix onibefore)\" = 763130"

# 2. Our flag: the keyring
as rm -f $FL; as /usr/libexec/oni-blue/browser-keyring
browse echo
ok "the cookie from before still opens" "grep -q '^/echo .*onibefore=kept' /tmp/cookie-srv.txt"
browse set2
ok "a new cookie is saved with the keyring's key (v11)" "test \"\$(prefix oni2)\" = 763131"
ok "Chromium's key is in the keyring" "as secret-tool search application chromium 2>&1 | grep -qi 'chromium'"

kill $srv 2>/dev/null
echo "server saw:"; sed 's/^/      /' /tmp/cookie-srv.txt
as rm -rf $UD
echo "pass $P fail $F"
