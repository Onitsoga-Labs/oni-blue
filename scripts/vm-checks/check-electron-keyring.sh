#!/bin/bash
# Test VM only (account oni/oni). Electron apps keep their own secrets in the keyring (owner,
# 2026-12-08): installing Signal or Slack from Flathub adds one variable to oni's Flatpak
# override, Signal moves an older account's plain-text key into the keyring and opens it
# again after a restart, and VS Code gets "password-store" in ~/.vscode/argv.json.
# docs/MAINTAINING.md -> Saved passwords. Run by scripts/vm-checks/run.sh electron-keyring,
# or as root with oni on the desktop:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-electron-keyring.sh
# Installs org.signal.Signal and com.slack.Slack (system, from Flathub; a rerun takes them
# out first and starts them with no data) and leaves them installed. Downloads VS Code's
# tarball to /var/tmp and links it as /usr/bin/code through a temporary /usr overlay (gone
# at the next restart). An electron-keyring in check-electron-keyring/ replaces the image's.
# Writes /mnt/oniout/check-electron-keyring.txt.
O=/mnt/oniout
exec > $O/check-electron-keyring.txt 2>&1
R=/run/user/1000
H=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H USER=oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
# wait_for SECONDS COMMAND: until the command succeeds
wait_for() { local i; for i in $(seq 1 "$1"); do eval "$2" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
EK=/usr/libexec/oni-blue/electron-keyring
OV=$H/.local/share/flatpak/overrides
D=$O/check-electron-keyring
unlocked=
unlock_usr() { [ -n "$unlocked" ] || { ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1; unlocked=1; }; }
if [ -f $D/electron-keyring ]; then
    echo "NOTE  using electron-keyring from $D, not the image's (delete it when done)"
    unlock_usr; install -m755 $D/electron-keyring $EK
fi
ok "units on for oni"          "as systemctl --user is-enabled oni-electron-keyring.service oni-electron-keyring.path"
ok "the path unit is watching" "as systemctl --user is-active oni-electron-keyring.path"
printf 'oni\n' | as /usr/libexec/oni-blue/passwords unlock >/dev/null

# Start a Flatpak in oni's session: the user manager has the desktop's variables
run_app() { as systemd-run --user --quiet --collect flatpak run "$@" >/dev/null 2>&1; }
running() { as flatpak ps --columns=application | grep -qx "$1"; }
kill_app() { as flatpak kill "$1" >/dev/null 2>&1; wait_for 15 "! running $1"; }
# fresh APP: install it again, with no data and no override, as on a new account
fresh() {
    kill_app $1
    flatpak info $1 >/dev/null 2>&1 && { timeout 300 flatpak uninstall -y --noninteractive --system $1 >/dev/null 2>&1; sleep 3; }
    rm -rf $H/.var/app/$1 $OV/$1
    timeout 1500 flatpak install -y --noninteractive --system flathub $1 >/dev/null 2>&1
}
# secret-tool prints attributes on stderr
keyring_has() { as secret-tool search --all xdg:schema chrome_libsecret_os_crypt_password_v2 2>&1 | grep -qi "$1"; }

echo "== Signal"
S=org.signal.Signal
SC=$H/.var/app/$S/config/Signal/config.json
ours() { grep -qx 'SIGNAL_PASSWORD_STORE=gnome-libsecret' $OV/$S; }
plain_key() { grep -q '"key"' $SC && ! grep -q encryptedKey $SC; }
moved() { grep -q encryptedKey $SC && grep -q '"safeStorageBackend": *"gnome_libsecret"' $SC; }
confirmed() { grep -q encryptedKey $SC && ! grep -q '"key"' $SC; }
fresh $S
ok "Signal installed" "flatpak info $S"
ok "installing it added SIGNAL_PASSWORD_STORE by itself" "wait_for 20 ours"
ok "electron-keyring --list says set" "as $EK --list | grep -q '^$S.*set\$'"
# An older account: Signal ran on basic (a person's own choice, which electron-keyring leaves alone)
as flatpak override --user --env=SIGNAL_PASSWORD_STORE=basic $S
as $EK >/dev/null
ok "a person's own value stays" "grep -qx 'SIGNAL_PASSWORD_STORE=basic' $OV/$S"
run_app --env=SIGNAL_DISABLE_ENCRYPTION_WARNING=1 $S
ok "basic: Signal starts and writes its key in plain text" "wait_for 90 plain_key"
sleep 10; kill_app $S
# A person who unsets it chose that too (flatpak writes NAME= and unset-environment)
as flatpak override --user --unset-env=SIGNAL_PASSWORD_STORE $S
as $EK >/dev/null
ok "an unset variable stays unset" "grep -qx 'SIGNAL_PASSWORD_STORE=' $OV/$S && grep -q 'unset-environment=.*SIGNAL_PASSWORD_STORE' $OV/$S"
# Back to no choice: electron-keyring adds ours
rm -f $OV/$S; as $EK >/dev/null
ok "with no choice, ours is added" "ours"
run_app $S
ok "keyring: Signal moves its key into the keyring" "wait_for 90 moved"
sleep 10; kill_app $S
run_app $S
ok "after a restart Signal opens it and drops the plain key" "wait_for 90 confirmed"
sleep 15
ok "Signal is still running (its database opened)" "running $S"
ok "no database error in Signal's log" "! grep -rqi 'Database startup error\|Detected change in safeStorage\|Failed to decrypt' $H/.var/app/$S/config/Signal/logs"
ok "Signal's key is in the keyring" "keyring_has 'application = Signal'"
kill_app $S

echo "== Electron's own choice (Signal's program without Flathub's launcher, no data)"
C=$H/.var/app/$S/config/Signal
as mv $C $C.oni-keep; as mv $OV/$S $OV/$S.oni-keep
backend() {   # backend ENV...: start Signal's program, print what it saved
    as rm -rf $C
    as systemd-run --user --quiet --collect flatpak run "$@" --command=zypak-wrapper $S /app/Signal/signal-desktop >/dev/null 2>&1
    wait_for 60 "grep -q '\"key\"\|encryptedKey' $C/config.json"; sleep 5
    tr -d '\n ' < $C/config.json | grep -o '"safeStorageBackend":"[a-z_]*"' | cut -d'"' -f4
    kill_app $S
}
nothing=$(backend); gnome=$(backend --env=GNOME_DESKTOP_SESSION_ID=this-is-deprecated)
echo "      nothing set: ${nothing:-basic (key in plain text)}; GNOME_DESKTOP_SESSION_ID: ${gnome:-basic}"
ok "with GNOME_DESKTOP_SESSION_ID, Electron picks the keyring" "test '$gnome' = gnome_libsecret"
[ -z "$nothing" ] || echo "NOTE  Electron now picks $nothing by itself: the settings may no longer be needed (docs: Saved passwords)"
as rm -rf $C; as mv $C.oni-keep $C; as mv $OV/$S.oni-keep $OV/$S

echo "== Slack"
K=com.slack.Slack
slack_ours() { grep -qx 'GNOME_DESKTOP_SESSION_ID=this-is-deprecated' $OV/$K; }
fresh $K
ok "Slack installed" "flatpak info $K"
ok "installing it added GNOME_DESKTOP_SESSION_ID by itself" "wait_for 20 slack_ours"
ok "electron-keyring --list says set" "as $EK --list | grep -q '^$K.*set\$'"
ok "Slack's sandbox gets it" "as flatpak run --command=printenv $K GNOME_DESKTOP_SESSION_ID | grep -qx this-is-deprecated"
run_app $K; sleep 30
ok "Slack starts and keeps running with it" "running $K"
kill_app $K

echo "== VS Code"
T=/var/tmp/oni-vscode
if [ ! -x $T/VSCode-linux-x64/code ]; then
    mkdir -p $T && timeout 600 curl -sSfL -o $T/code.tar.gz https://update.code.visualstudio.com/latest/linux-x64/stable \
        && tar -xzf $T/code.tar.gz -C $T && rm -f $T/code.tar.gz && chown -R oni:oni $T
fi
ok "VS Code downloaded" "test -x $T/VSCode-linux-x64/code"
unlock_usr; [ -e /usr/bin/code ] || ln -s $T/VSCode-linux-x64/bin/code /usr/bin/code
AJ=$H/.vscode/argv.json
as rm -f $AJ; as $EK >/dev/null
ok "argv.json gets password-store" "grep -q '\"password-store\": \"gnome-libsecret\"' $AJ"
ok "electron-keyring --list says set" "as $EK --list | grep -q '^code.*set\$'"
VU=$H/.oni-vscode-check
# VS Code logs at start whether it can encrypt secrets; without a keyring it can't, and
# keeps sign-ins in memory only (gone at the next start)
code_encrypts() {   # start VS Code with no data, print true or false from its trace log
    as rm -rf $VU
    as systemd-run --user --quiet --collect --unit oni-check-code $T/VSCode-linux-x64/code --log trace \
        --user-data-dir=$VU/data --extensions-dir=$VU/ext --disable-workspace-trust >/dev/null 2>&1
    wait_for 60 "grep -rqa 'Encryption is available:' $VU/data/logs"; sleep 2
    grep -rhoa 'Encryption is available: *[a-z]*' $VU/data/logs | tail -1 | awk '{print $NF}'
    as systemctl --user stop oni-check-code 2>/dev/null; sleep 2
}
with=$(code_encrypts)
as cp $AJ $AJ.oni-keep; as sh -c "printf '{\n}\n' > $AJ"
without=$(code_encrypts)
as mv $AJ.oni-keep $AJ; as rm -rf $VU
echo "      VS Code can encrypt with it: ${with:-no log line}; without: ${without:-no log line}"
ok "VS Code with password-store keeps secrets in the keyring" "test '$with' = true"
[ "$without" = true ] && echo "NOTE  VS Code now uses the keyring by itself: argv.json may no longer need it"

echo "pass $P fail $F"
