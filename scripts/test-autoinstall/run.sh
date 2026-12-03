#!/usr/bin/env bash
# Offline test of the unattended test install (ONI-173). No VM, nothing installed.
#  1. Backend: `oni-install autoinstall` with answers from a fake fw_cfg file and a fake
#     disk list: good answers come out checked, with privacy choices off unless asked;
#     bad answers and no answers give nothing. Runs here (bash and jq).
#  2. Wizard: the real installer shell.qml, offscreen in the installer image (podman),
#     with a fake sudo/backend. It must click through by itself and hand `finish` the
#     account.json a person's install would, then restart; without answers it must touch
#     nothing. About 45 s. Skipped with --no-wizard or
#     when the image isn't there. IMAGE=... picks another image.
# Must end with "failed 0".
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
BACKEND="$repo/installer/files/usr/libexec/oni-blue/oni-install"
QML="$repo/installer/files/usr/share/oni-blue/installer/shell.qml"
IMAGE="${IMAGE:-localhost/oni-blue-installer:dev}"
tmp="$(mktemp -d)"; [ -n "${KEEP:-}" ] && echo "keeping $tmp" || trap 'rm -rf "$tmp"' EXIT
pass=0 fail=0
ok() { echo "  PASS $*"; pass=$((pass+1)); }
no() { echo "  FAIL $*"; fail=$((fail+1)); }
j() { jq -e "$@" >/dev/null; }
check() { local what="$1"; shift; if "$@"; then ok "$what"; else no "$what"; fi; }

# A copy of the real backend that reads $tmp/fwcfg instead of /sys/firmware, sees one
# 64 GB virtual disk (/dev/vda), and runs without root
fake_backend() { # fake_backend OUT FWCFG
    sed "s|^AUTO_FWCFG=.*|AUTO_FWCFG=$2|" "$BACKEND" | awk '
        /^case "\$\{1:-\}" in/ && !done {
            print "need_root() { :; }"
            print "modprobe() { :; }"
            print "cmd_disks() { echo '"'"'[{\"name\":\"vda\",\"path\":\"/dev/vda\",\"size\":68719476736,\"model\":\"Virtual disk\",\"kind\":\"Virtual disk\",\"removable\":false,\"transport\":\"\"}]'"'"'; }"
            print "RUN=" ENVIRON["FAKE_RUN"]
            done = 1
        }
        { print }' > "$1"
    chmod +x "$1"
}
export FAKE_RUN="$tmp/run"
fake_backend "$tmp/oni-install" "$tmp/fwcfg"
grep -q '^AUTO_FWCFG=/sys/firmware/qemu_fw_cfg/by_name/opt/oni-blue/autoinstall/raw$' "$BACKEND" \
    && ok "backend reads the answers from QEMU fw_cfg only" || no "backend's AUTO_FWCFG path changed"
grep -q "$tmp/fwcfg" "$tmp/oni-install" && ok "test copy reads the fake fw_cfg" || no "test copy still reads /sys"

answers() { bash "$tmp/oni-install" autoinstall 2>"$tmp/err"; }

echo "== backend: oni-install autoinstall"
rm -f "$tmp/fwcfg"
out="$(answers)"; rc=$?
check "no fw_cfg file: nothing, exit 0 (a normal install)" test -z "$out" -a "$rc" = 0

cp "$repo/scripts/autoinstall.example.json" "$tmp/fwcfg"
out="$(answers)"
check "example answers are accepted" test -n "$out"
check "example: disk /dev/vda, account oni" j '.disk == "/dev/vda" and .username == "oni" and .password == "oni" and .encrypt == false' <<<"$out"
check "example: serial login, automatic login and restart on" j '.serial == true and .autologin == true and .reboot == true' <<<"$out"

echo '{"disk":"/dev/vda","username":"oni","password":"oni"}' > "$tmp/fwcfg"
out="$(answers)"
check "least answers: privacy choices all off" j '.weather == "off" and .countme == false and .brewanalytics == false and .netcheck == false and has("artcraft") == false' <<<"$out"
check "least answers: the wizard's own pick for walls" j '.walls == "all"' <<<"$out"
check "least answers: full name from the username" j '.fullname == "oni" and .keymap == "us"' <<<"$out"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","android":"google"}' > "$tmp/fwcfg"
check "old answers with android: accepted, android left out" j 'has("android") | not' <<<"$(answers)"
# No Browser screen since 2026-12-02 (GNOME Web ships in the image); older answers still work
echo '{"disk":"/dev/vda","username":"oni","password":"oni","browsers":["firefox"],"browserasked":true,"artcraft":true}' > "$tmp/fwcfg"
check "old answers with browsers or artcraft: accepted, both left out" j 'has("browsers") or has("browserasked") or has("artcraft") | not' <<<"$(answers)"

echo '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"weather":"city","weathercity":"Lisbon","browsers":["firefox"],"walls":[],"countme":true}' > "$tmp/fwcfg"
out="$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","lang":"zh_TW"}' > "$tmp/fwcfg"
check "a language from the list is accepted" j '.lang == "zh_TW"' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","tbleft":true}' > "$tmp/fwcfg"
check "window buttons on the left can be asked for" j '.tbleft == true' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","notch":true}' > "$tmp/fwcfg"
check "a notch can be asked for" j '.notch == true' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","ramsaver":false}' > "$tmp/fwcfg"
check "RAM saver can be turned off" j '.ramsaver == false' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni"}' > "$tmp/fwcfg"
check "RAM saver not given: the wizard's recommendation decides" j '.ramsaver == null' <<<"$(answers)"
check "terminal logo not given: on" j '.fastfetch == true' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","fastfetch":false}' > "$tmp/fwcfg"
check "terminal logo can be turned off" j '.fastfetch == false' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni"}' > "$tmp/fwcfg"
check "unlock not given: the disk password alone, no PIN" j '.unlock == "password" and .pin == ""' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"unlock":"pin","pin":"2468"}' > "$tmp/fwcfg"
check "PIN login can be asked for" j '.unlock == "pin" and .pin == "2468"' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"unlock":"tpm","pin":"2468"}' > "$tmp/fwcfg"
check "PIN at start-up (tpm) is no longer an answer" test -z "$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"pin":"2468"}' > "$tmp/fwcfg"
check "encrypted with a PIN, unlock not given: PIN at the login screen (the wizard's default)" j '.unlock == "pin" and .pin == "2468"' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true}' > "$tmp/fwcfg"
check "encrypted without a PIN: the disk password alone" j '.unlock == "password"' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","mousenatural":true}' > "$tmp/fwcfg"
check "a reversed mouse wheel can be asked for" j '.mousenatural == true' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni"}' > "$tmp/fwcfg"
check "mouse wheel not given: follows from" j '.mousenatural == null' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni","avatar":"fox"}' > "$tmp/fwcfg"
check "an avatar can be asked for" j '.avatar == "fox"' <<<"$(answers)"
echo '{"disk":"/dev/vda","username":"oni","password":"oni"}' > "$tmp/fwcfg"
check "avatar not given: none (a test install is the same each time)" j '.avatar == ""' <<<"$(answers)"
cp "$repo/scripts/autoinstall.example.json" "$tmp/fwcfg"
check "example: no language (English or the live system's)" j '.lang == ""' <<<"$(answers)"
check "answers turn single things on" j '.encrypt and .weather == "city" and .weathercity == "Lisbon" and .walls == [] and .countme' <<<"$out"

bad() { # bad WHAT JSON
    printf '%s' "$2" > "$tmp/fwcfg"
    out="$(answers)"; rc=$?
    if [ -z "$out" ] && [ "$rc" != 0 ] && grep -q "answers not used" "$tmp/err"; then ok "refused: $1"
    else no "not refused: $1 (rc $rc, out $out)"; fi
}
bad "a disk the installer doesn't offer" '{"disk":"/dev/sda","username":"oni","password":"oni"}'
bad "no disk" '{"username":"oni","password":"oni"}'
bad "no password" '{"disk":"/dev/vda","username":"oni"}'
bad "a tbleft that is not true or false" '{"disk":"/dev/vda","username":"oni","password":"oni","tbleft":"left"}'
bad "a mousenatural that is not true or false" '{"disk":"/dev/vda","username":"oni","password":"oni","mousenatural":"on"}'
bad "an avatar that is not an id" '{"disk":"/dev/vda","username":"oni","password":"oni","avatar":"../../etc/shadow"}'
bad "a bad username" '{"disk":"/dev/vda","username":"Root Me","password":"x"}'
bad "encrypt as text" '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":"yes"}'
bad "city weather without a city" '{"disk":"/dev/vda","username":"oni","password":"oni","weather":"city"}'
bad "a language the wizard doesn't have" '{"disk":"/dev/vda","username":"oni","password":"oni","lang":"xx"}'
bad "walls as text" '{"disk":"/dev/vda","username":"oni","password":"oni","walls":"none"}'
bad "not JSON" 'disk=/dev/vda'
bad "a list, not an object" '[1,2]'
bad "a PIN without encryption" '{"disk":"/dev/vda","username":"oni","password":"oni","unlock":"pin","pin":"2468"}'
bad "a PIN with letters" '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"unlock":"pin","pin":"24a8"}'
bad "a PIN too short" '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"unlock":"pin","pin":"123"}'
bad "an unknown unlock" '{"disk":"/dev/vda","username":"oni","password":"oni","encrypt":true,"unlock":"face","pin":"2468"}'
check "the reason is logged" grep -q "answers not used" "$tmp/err"

echo "== backend: the disk list says what is on each disk"
diskinfo() { # lsblk JSON on stdin -> cmd_disks' list
    local f; f="$(cat)"
    eval "$(sed -n '/^cmd_disks() {/,/^}/p' "$BACKEND")"
    live_disk() { echo sdz; }; lsblk() { printf '%s' "$f"; }
    cmd_disks
}
P() { printf '{"name":"%s","size":1,"type":"part","fstype":%s,"label":%s,"parttype":"%s"}' "$1" "$2" "$3" "$4"; }
D() { local n="$1" t="$2" r="$3"; shift 3; local IFS=,; printf '{"name":"%s","size":64000000000,"type":"disk","ro":false,"rm":false,"rota":%s,"tran":"%s","model":"M","vendor":null,"children":[%s]}' "$n" "$r" "$t" "$*"; }
win="$(D nvme0n1 nvme false "$(P p1 '"vfat"' '"SYSTEM"' c12a7328-f81f-11d2-ba4b-00a0c93ec93b)" "$(P p2 null null e3c9e316-0b5c-4db8-817d-f92df00215ae)" "$(P p3 '"ntfs"' '"Windows"' ebd0a0a2-b9e5-4433-87c0-68b6b72699c7)")"
mac="$(D sda sata false "$(P a1 '"apfs"' '"Macintosh HD"' 7c3457ef-0000-11aa-aa11-00306543ecac)")"
data="$(D sdb usb true "$(P b1 '"exfat"' '"Photos"' ebd0a0a2-b9e5-4433-87c0-68b6b72699c7)")"
lux="$(D sdc sata true "$(P c1 '"crypto_LUKS"' null 0fc63daf-8483-4772-8e79-3d69d8477de4)")"
empty='{"name":"vda","size":64000000000,"type":"disk","ro":false,"rm":false,"rota":false,"tran":null,"model":null,"vendor":"0x1af4"}'
live='{"name":"sdz","size":64000000000,"type":"disk","ro":false,"rm":true,"rota":false,"tran":"usb","model":"Stick","vendor":null}'
dl="$(printf '{"blockdevices":[%s,%s,%s,%s,%s,%s]}' "$win" "$mac" "$data" "$lux" "$empty" "$live" | diskinfo)"
check "disks: Windows found by its reserved partition, not called plain files" j '.[] | select(.name == "nvme0n1") | .systems == ["windows"] and .media == "nvme" and .labels == ["Windows"]' <<<"$dl"
check "disks: a Mac disk by APFS, with its name" j '.[] | select(.name == "sda") | .systems == ["macos"] and .labels == ["Macintosh HD"] and .media == "ssd"' <<<"$dl"
check "disks: a USB disk with files, and its label" j '.[] | select(.name == "sdb") | .systems == ["files"] and .media == "usb" and .removable and .labels == ["Photos"]' <<<"$dl"
check "disks: Linux encryption, hard drive" j '.[] | select(.name == "sdc") | .systems == ["encrypted"] and .media == "hdd"' <<<"$dl"
check "disks: an empty disk has no partitions" j '.[] | select(.name == "vda") | .systems == [] and .parts == 0 and .model == "Virtual disk"' <<<"$dl"
check "disks: the installer's own stick is never offered" j 'all(.[]; .name != "sdz") and length == 5' <<<"$dl"

echo "== backend: serial login and automatic login only for test installs"
# finish's automatic login, run alone on a fake new system
autologin() { # autologin ROOT: finish's block, with and without answers
    local d="$1" user=oni LOG="$1/install.log"
    mkdir -p "$d/etc/greetd"; cp "$repo/system_files/etc/greetd/config.toml" "$d/etc/greetd/"
    eval "$(sed -n '/# Test installs only (the fw_cfg answers, see auto_answers): the account logs in/,/^    fi$/p' "$BACKEND")"
}
( source <(sed -n '/^AUTO_FWCFG=/,/^}/p' "$tmp/oni-install"; grep "^cmd_disks() { echo" "$tmp/oni-install")
  cp "$repo/scripts/autoinstall.example.json" "$tmp/fwcfg"; autologin "$tmp/sys1"
  rm -f "$tmp/fwcfg"; autologin "$tmp/sys2" )
check "test install: greetd logs oni in by itself" \
    sh -c "grep -qx '\[initial_session\]' '$tmp/sys1/etc/greetd/config.toml' && grep -qx 'user = \"oni\"' '$tmp/sys1/etc/greetd/config.toml'"
check "test install: ...into Hyprland, login screen kept" \
    sh -c "grep -q '^command = \"uwsm start -g -1 -e -D Hyprland hyprland.desktop\"' '$tmp/sys1/etc/greetd/config.toml' && grep -q dms-greeter '$tmp/sys1/etc/greetd/config.toml'"
check "normal install: no automatic login" cmp -s "$tmp/sys2/etc/greetd/config.toml" "$repo/system_files/etc/greetd/config.toml"
# start's console= arguments sit behind auto_answers (the fw_cfg answers), nowhere else
check "console= sits behind the fw_cfg answers" grep -q 'if auto="$(auto_answers 2>/dev/null)" && \[ "$(jq -r .serial <<<"$auto")" = true \]' "$BACKEND"

echo "== backend: finish's PIN and TPM choice"
unlockof() { # unlockof ENCRYPT TPM UNLOCK PIN: finish's choice, as "unlock pin", or "refused"
    local RUN="$tmp/run-unlock" json
    mkdir -p "$RUN"; echo "$1" > "$RUN/encrypt"; echo "$2" > "$RUN/tpm"
    json="$(jq -n --arg u "$3" --arg p "$4" '{unlock: $u, pin: $p}')"
    ( die() { echo refused; exit 0; }
      get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
      eval "$(sed -n '/# PIN login: only on an encrypted disk/,/|| die "A PIN is needed."/p' "$BACKEND")"
      echo "$unlock $pin" )
}
check "finish: a PIN on an encrypted disk" test "$(unlockof 1 0 pin 2468)" = "pin 2468"
check "finish: no PIN on a plain disk, whatever was asked" test "$(unlockof 0 0 pin 2468)" = "password "
check "finish: the chip doesn't change the PIN choice" test "$(unlockof 1 1 pin 2468)" = "pin 2468" -a "$(unlockof 1 1 password 2468)" = "password "
check "finish: a PIN with letters or none is refused" test "$(unlockof 1 0 pin 24a8)" = refused -a "$(unlockof 1 1 pin '')" = refused
check "finish: an old \"tpm\" answer is the password alone" test "$(unlockof 1 1 tpm 2468)" = "password "
check "finish: the password alone keeps no PIN" test "$(unlockof 1 0 password 2468)" = "password "
check "start: --tpm only on a computer with a TPM 2.0 chip" grep -q 'tpm_version_major 2>/dev/null)" = 2 \] \\$' "$BACKEND"
check "start: --tpm uses systemd's own TPM2 code (a wrong password goes to the recovery key)" grep -q 'tpm" = 1 \] && kargs+=(--karg systemd.setenv=SYSTEMD_CRYPTSETUP_USE_TOKEN_MODULE=0)' "$BACKEND"

check "finish: the chip enrolment has no PCRs (updates never ask for the recovery key)" grep -q -- '--tpm2-with-pin=yes --tpm2-pcrs= "$root"' "$BACKEND"
check "finish: no plain password slot next to the chip (only when the chip is off or failed)" test "$(grep -c luksAddKey "$BACKEND"):$(sed -n '/if \[ "$chip" != 1 \]; then/,/^        fi$/p' "$BACKEND" | grep -c luksAddKey)" = 1:1
check "finish: the chip gets the new PIN as NEWPIN (PIN alone waits for a prompt)" grep -q 'NEWPIN="$pass" PIN="$pass" systemd-cryptenroll' "$BACKEND"
check "finish: a failed chip falls back to a plain slot only for 10 characters" grep -q '\[ "${#pass}" -ge 10 \] || die "The security chip' "$BACKEND"
check "finish: the recovery key goes to the wizard only, never the log" bash -c 'grep -q "echo \"RECOVERY \$rk\"" "$0" && ! grep -q "RECOVERY.*>> *\"\$LOG\"" "$0"' "$BACKEND"
check "finish: the password rule (10, or 6 with the chip) is checked here too" grep -q 'local min=10; \[ "$chip" = 1 \] && min=6' "$BACKEND"

echo "== backend: the wizard's language is the system's language"
langblock() { # langblock LANG [KEYMAP]: finish's lines on a fake system; prints locale.conf
    local d="$tmp/sys-lang" LOG="$tmp/lang.log" keymap="${2:-us}" json
    json="$(jq -n --arg l "$1" '{lang: $l}')"
    mkdir -p "$d/etc"; rm -f "$d/etc/locale.conf"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    chroot() { printf '%s\n' C.utf8 de_DE.utf8 de_CH.utf8 en_GB.utf8 en_US.utf8 pt_BR.utf8 zh_TW.utf8; }  # the image's locale -a, in short
    eval "$(sed -n '/^    local lang loc$/,/^    echo "system language/p' "$BACKEND")"
    unset -f chroot
    cat "$d/etc/locale.conf"
}
check "lang de: German system" test "$(langblock de)" = "LANG=de_DE.UTF-8"
check "lang de with a Swiss keyboard: Swiss German" test "$(langblock de ch)" = "LANG=de_CH.UTF-8"
check "lang pt: Brazilian Portuguese, as DMS's pt" test "$(langblock pt)" = "LANG=pt_BR.UTF-8"
check "lang zh_TW: Traditional Chinese" test "$(langblock zh_TW)" = "LANG=zh_TW.UTF-8"
check "no lang or English: US English, UK with a UK keyboard" test "$(langblock '')" = "LANG=en_US.UTF-8" -a "$(langblock en gb)" = "LANG=en_GB.UTF-8"
check "a locale the image lacks: English" test "$(langblock ko)" = "LANG=en_US.UTF-8"
check "a language the wizard doesn't have: English" test "$(langblock 'x"; rm -rf /')" = "LANG=en_US.UTF-8"
check "DMS's own Language is left alone (DMS follows the system)" bash -c "! grep -q '\.locale = ' '$BACKEND'"

echo "== backend: finish seeds the window buttons' side once, only for left"
tbblock() { # tbblock SIDE: finish's lines on a fake home; prints Title bars' style file
    local h="$tmp/tb-$1" LOG="$tmp/tb.log" json
    json="$(jq -n --arg s "$1" '{tbside: $s}')"
    mkdir -p "$h/.config/hypr"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    eval "$(sed -n '/^    local tbside=right$/,/^    fi$/p' "$BACKEND")"
    cat "$h/.config/hypr/hyprbars-style.txt" 2>/dev/null || echo none
}
check "tbside left: Title bars' file says side=left" test "$(tbblock left)" = side=left
check "tbside right or none: no file (right is Title bars' default)" test "$(tbblock right)" = none -a "$(tbblock '')" = none

echo "== backend: finish gives the account its picture, where AccountsService reads it"
avblock() { # avblock ID [USERFILE]: avatar_for on a fake root; prints the icon's size and the user file
    local d="$tmp/av-$1" LOG="$tmp/av.log"
    rm -rf "$d"; mkdir -p "$d/usr/share/oni-blue/avatars" "$d/var/lib"
    cp "$repo/branding/avatars/avatars.json" "$d/usr/share/oni-blue/avatars/"
    printf 'png' > "$d/usr/share/oni-blue/avatars/fox.png"
    [ -z "${2:-}" ] || { mkdir -p "$d/var/lib/AccountsService/users"; printf '%b' "$2" > "$d/var/lib/AccountsService/users/oni"; }
    eval "$(sed -n '/^avatar_for() (/,/^)$/p' "$BACKEND")"
    avatar_for "$d" oni "$1"
    stat -c '%s %a' "$d/var/lib/AccountsService/icons/oni" 2>/dev/null || echo "no icon"
    cat "$d/var/lib/AccountsService/users/oni" 2>/dev/null; stat -c '%a' "$d/var/lib/AccountsService/users/oni" 2>/dev/null
}
check "avatar: the picture is the account's icon, and the user file points at it" test "$(avblock fox | tr '\n' '|')" = "3 644|[User]|Icon=/var/lib/AccountsService/icons/oni|600|"
check "avatar: other keys in a user file are kept" test "$(avblock fox '[User]\nLanguage=de_DE.UTF-8\nIcon=/old.png\n' | tr '\n' '|')" = "3 644|[User]|Icon=/var/lib/AccountsService/icons/oni|Language=de_DE.UTF-8|600|"
check "avatar: an id not in the image's list gives no picture, and no error" test "$(avblock no-such-face | tr '\n' '|')" = "no icon|"
check "avatar: none asked for, nothing written" test "$(avblock '' | tr '\n' '|')" = "no icon|"

echo "== backend: finish seeds DMS's touchpad and mouse scrolling apart"
scrollblock() { # scrollblock SCROLL MOUSENATURAL [FROM]: finish's lines on a copy of /etc/skel's DMS settings; with FROM, the first-login marker
    local h="$tmp/scroll-$1-$2-${3:-}" json scroll="$1" from="${3:-default}" cmdcopy=off
    json="$(jq -n --arg m "$2" '{mousenatural: $m}')"
    mkdir -p "$h/.config/dms"; cp "$repo/system_files/etc/skel/.config/dms/settings.json" "$h/.config/dms/"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    eval "$(sed -n '/^    setjson() {/,/^    }/p' "$BACKEND")"
    eval "$(sed -n '/^    local tnat=false mnat=false$/,/^    fi$/p' "$BACKEND")"
    if [ -n "${3:-}" ]; then cat "$h/.local/state/oni-blue/presets-pending" 2>/dev/null || echo "no marker"; return; fi
    jq -c '[.touchpadNaturalScroll, .mouseNaturalScroll]' "$h/.config/dms/settings.json"; echo "$scroll"
}
check "scroll mac + mouse: both natural" test "$(scrollblock mac 1 | tr '\n' ' ')" = "[true,true] mac "
check "scroll windows, no mouse: touchpad only" test "$(scrollblock windows '' | tr '\n' ' ')" = "[true,false] windows "
check "scroll default + mouse: mouse only, no preset" test "$(scrollblock default 1 | tr '\n' ' ')" = "[false,true] default "
check "scroll mac without the mouse: the marker says windows" test "$(scrollblock mac '' | tr '\n' ' ')" = "[true,false] windows "
check "Mac keys, touchpad off, mouse on: the marker leaves scrolling to DMS's keys" test "$(scrollblock default 1 mac)" = "keys=mac gestures=mac  cmdcopy=off"
check "Mac keys and scrolling: the marker says mac" test "$(scrollblock mac 1 mac)" = "keys=mac gestures=mac scroll=mac cmdcopy=off"

echo "== backend: finish keeps the bar's middle free for a notch, only when asked"
notchblock() { # notchblock 1|"": finish's lines on a copy of /etc/skel's DMS settings; prints the bar
    local h="$tmp/notch-$1" LOG="$tmp/notch.log" json
    json="$(jq -n --arg n "$1" '{notch: $n}')"
    mkdir -p "$h/.config/dms"; cp "$repo/system_files/etc/skel/.config/dms/settings.json" "$h/.config/dms/"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    eval "$(sed -n '/^    setjson() {/,/^    }/p' "$BACKEND")"
    eval "$(sed -n '/^    local notch=no$/,/^    fi$/p' "$BACKEND")"
    jq -c '.barConfigs[0] | def wid: if type == "object" then .id else . end; {l: [.leftWidgets[] | wid], c: .centerWidgets, r: [.rightWidgets[] | wid]}' "$h/.config/dms/settings.json"
}
nb="$(notchblock 1)"; skelbar="$(jq -c '.barConfigs[0] | [.leftWidgets, .centerWidgets, .rightWidgets] | map(length) | add' "$repo/system_files/etc/skel/.config/dms/settings.json")"
check "notch: only a 400 px Spacer in the middle" j '.c == [{"id": "spacer", "enabled": true, "size": 400}]' <<<"$nb"
check "notch: monitors, music and the three buttons end the left side, the clock starts the right" j '.l[-6:] == ["cpuUsage", "memUsage", "music", "oniLightDark", "windowTransparency", "oniColorPicker"] and .r[0] == "clock" and .r[1] == "weather"' <<<"$nb"
check "notch: every widget kept, on the left or the right" test "$(jq '(.l | length) + (.r | length)' <<<"$nb")" = "$skelbar"
check "no notch: the bar stays as /etc/skel has it" test "$(notchblock '' | jq -c .c)" = "$(jq -c '.barConfigs[0].centerWidgets' "$repo/system_files/etc/skel/.config/dms/settings.json")"

echo "== backend: finish turns the terminal logo off only when asked"
ffblock() { # ffblock 1|"": finish's lines on an empty home; prints "marker" when it's off
    local h="$tmp/ff-$1" json
    json="$(jq -n --arg n "$1" '{fastfetch: $n}')"
    mkdir -p "$h"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    eval "$(sed -n '/^    local fastfetch=on$/,/^    fi$/p' "$BACKEND")"
    [ -f "$h/.config/oni-blue/fastfetch-off" ] && echo marker || echo none
}
check "terminal logo on: no marker" test "$(ffblock 1)" = none
check "terminal logo off: the marker ujust fastfetch uses" test "$(ffblock '')" = marker
check "the marker is the one fastfetch's fish file checks" grep -q 'fastfetch-off' "$repo/system_files/usr/share/fish/vendor_conf.d/oni-blue-fastfetch.fish"

echo "== backend: finish seeds RAM saver only when asked"
ramblock() { # ramblock 1|"": finish's lines on a copy of /etc/skel's DMS files; prints the settings it set
    local h="$tmp/ram-$1" LOG="$tmp/ram.log" json d="$repo/system_files"
    json="$(jq -n --arg n "$1" '{ramsaver: $n}')"
    mkdir -p "$h/.config/dms" "$h/.local/state"
    cp "$repo/system_files/etc/skel/.config/dms/"{settings,plugin_settings}.json "$h/.config/dms/"
    get() { jq -r --arg k "$1" '.[$k] // ""' <<<"$json"; }
    eval "$(sed -n '/^    local ramsaver=off$/,/^    fi$/p' "$BACKEND")"
    jq -c --slurpfile p "$h/.config/dms/plugin_settings.json" '{blur: .blurEnabled, frame: .frameEnabled, opacity: .hyprlandWindowOpacity, plugin: $p[0].windowTransparency.enabled}' "$h/.config/dms/settings.json"
    [ -f "$h/.local/state/oni-blue/ram-saver.json" ] && echo saved
}
if ! command -v python3 >/dev/null; then
    echo "  skipped: no python3 here (the live system and CI have it)"
else
    rb="$(ramblock 1)"
    check "RAM saver: no blur, no frame, solid windows, see-through button off" j '.blur == false and .frame == false and .opacity == 100 and .plugin == false' <<<"$(head -1 <<<"$rb")"
    check "RAM saver: what it changed is saved, so off can put it back" test "$(tail -1 <<<"$rb")" = saved
    check "no RAM saver: the look stays as /etc/skel has it" j '.blur == true and .opacity == 87' <<<"$(ramblock '')"
fi

if [ "${1:-}" = --no-wizard ]; then
    echo "== wizard: skipped (--no-wizard)"
elif ! command -v podman >/dev/null || ! podman image exists "$IMAGE" 2>/dev/null; then
    echo "== wizard: skipped (no podman or no $IMAGE)"
else
    echo "== wizard: shell.qml clicks through by itself (offscreen)"
    w="$tmp/w"; mkdir -p "$w/bin" "$w/out"
    # The example's answers, with the language button set to German (ONI-165)
    jq '.lang = "de"' "$repo/scripts/autoinstall.example.json" > "$w/fwcfg"
    FAKE_RUN=/w/run fake_backend "$w/oni-install" /w/fwcfg
    # Offscreen has no Wayland, so no layer-shell window: the same wizard in a plain window
    sed -E 's/^(\s*)PanelWindow \{/\1FloatingWindow {/; /^\s*(WlrLayershell\.|exclusionMode:|anchors \{ top: true; bottom: true; left: true; right: true \})/d' \
        "$QML" > "$w/shell.qml"
    check "offscreen copy differs only in the window" \
        test "$(diff "$QML" "$w/shell.qml" | grep -c '^[<>]')" = 7
    # sudo -n BACKEND ARGS: the real (test copy) backend for disks and autoinstall;
    # start and finish only say their steps, and finish keeps the account.json it got
    cat > "$w/bin/sudo" <<'EOF'
#!/bin/bash
[ "$1" = -n ] && shift
shift   # the backend's path
echo "sudo $*" >> /w/out/calls.log
case "$1" in
    disks|autoinstall) exec bash /w/oni-install "$@" ;;
    start) echo "STEP prepare Getting the disk ready"; sleep 2; echo "STEP copy Copying"; sleep 2
           echo "STEP copied Done"; exit 0 ;;
    finish) cat > /w/out/account.json; for s in wait account settings unmount done; do echo "STEP $s x"; sleep 0.3; done ;;
    unplug-watch) echo "STICK none" ;;
esac
EOF
    printf '#!/bin/sh\necho "systemctl $*" >> /w/out/calls.log\n' > "$w/bin/systemctl"
    printf '#!/bin/sh\n:\n' > "$w/bin/hyprctl"
    # A cable is plugged in
    cat > "$w/bin/nmcli" <<'EOF'
#!/bin/sh
case "$*" in *TYPE,STATE,CONNECTION*) echo "ethernet:connected:Wired" ;; esac
EOF
    chmod +x "$w/bin/"*
    wizard() { # wizard SECONDS: qs runs until it asks for the restart, or SECONDS
        rm -rf "$w/out"; mkdir -p "$w/out"
        # The wizard's words: its translations and the shared helper (an older image lacks them)
        podman run --rm --pull=never -v "$w:/w:z" -v "$w/shell.qml:/usr/share/oni-blue/installer/shell.qml:ro,z" \
            -v "$repo/installer/files/usr/share/oni-blue/installer/translations:/usr/share/oni-blue/installer/translations:ro,z" \
            -v "$repo/system_files/usr/share/oni-blue/i18n/OniI18n.qml:/usr/share/oni-blue/installer/OniI18n.qml:ro,z" \
            -e QT_QPA_PLATFORM=offscreen -e XDG_RUNTIME_DIR=/tmp -e LANG=C.UTF-8 -e PATH=/w/bin:/usr/local/bin:/usr/bin:/usr/sbin \
            --entrypoint sh "$IMAGE" -c 'qs -p /usr/share/oni-blue/installer/shell.qml > /w/out/qs.log 2>&1 & q=$!
                for i in $(seq "$0"); do grep -q "systemctl reboot" /w/out/calls.log 2>/dev/null && break; sleep 1; done
                kill $q' "$1"
    }
    # No answers (every real install): the wizard waits for a person
    mv "$w/fwcfg" "$w/fwcfg.off"
    wizard 20
    check "no answers: the wizard asked, then touched no disk" \
        test "$(grep -c . "$w/out/calls.log")" -ge 2 -a -z "$(grep -E 'sudo (start|finish)|reboot' "$w/out/calls.log")"
    mv "$w/fwcfg.off" "$w/fwcfg"
    wizard 120
    acc="$w/out/account.json"
    check "wizard read the answers" grep -q "sudo autoinstall" "$w/out/calls.log"
    check "wizard started the copy on /dev/vda, not encrypted" grep -qx "sudo start /dev/vda" "$w/out/calls.log"
    check "wizard ran finish" test -s "$acc"
    check "account.json: oni / oni, the hostname from the answers" j '.username == "oni" and .password == "oni" and .fullname == "Oni" and .hostname == "oni-blue-test"' "$acc"
    check "account.json: time zone and keyboard" j '.timezone == "UTC" and .keymap == "us"' "$acc"
    check "account.json: privacy choices off" j '.weather == "off" and .countme == "" and .brewanalytics == "" and .netcheck == ""' "$acc"
    check "account.json: every wallpaper kept, as the screen starts" j '(.walls | split(" ") | length) >= 14' "$acc"
    check "account.json: the same keys the wizard always sends" j 'keys == (["username","fullname","password","hostname","timezone","keymap","weather","weathercity","weatherplace","walls","countme","brewanalytics","netcheck","light","from","scroll","mousenatural","cmdcopy","tbside","notch","ramsaver","fastfetch","unlock","pin","lang","avatar"] | sort)' "$acc"
    check "account.json: window buttons on the right (not coming from a Mac)" j '.tbside == "right"' "$acc"
    check "account.json: no notch, as the screen starts" j '.notch == ""' "$acc"
    check "account.json: from default, so no natural scrolling on touchpad or mouse" j '.scroll == "default" and .mousenatural == ""' "$acc"
    check "account.json: the avatar from the answers (no random pick)" j '.avatar == "oni-grin"' "$acc"
    check "account.json: terminal logo on, no PIN (as the answers say)" j '.fastfetch == "1" and .unlock == "password" and .pin == ""' "$acc"
    check "account.json: the language picked (German), for the system language" j '.lang == "de"' "$acc"
    check "wizard: no QML errors" test -z "$(grep -E 'ERROR|TypeError|ReferenceError|is not defined|Cannot assign' "$w/out/qs.log")"
    check "restarted at the end" grep -q "systemctl reboot" "$w/out/calls.log"
    grep -o "autoinstall: .*" "$w/out/qs.log" | sed 's/^/    wizard log: /'
    if [ "$fail" != 0 ]; then echo "--- qs log"; grep -iE "autoinstall|error|warn" "$w/out/qs.log" | head -30; echo "--- calls"; cat "$w/out/calls.log" 2>/dev/null; fi
fi

echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
