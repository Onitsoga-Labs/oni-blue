#!/bin/bash
# Languages check. Test VM only (account oni/oni), run as root while oni is logged in:
#   sudo bash /mnt/oniout/check-i18n.sh      (scripts/vm-checks/run.sh i18n does this)
# Writes /mnt/oniout/check-i18n.txt and i18n-*.png. Switches DMS's Language to German,
# then Arabic, for the screenshots, and puts oni's own setting back at the end.
O=/mnt/oniout; R=/run/user/1000; H=/var/home/oni
W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)"); SIG=$(ls $R/hypr 2>/dev/null | head -1)
SE=$H/.local/state/dms/session.json; T=/usr/share/oni-blue/i18n/oni-tr
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland \
       DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
exec > $O/check-i18n.txt 2>&1
PASS=0; FAILS=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1"; FAILS=$((FAILS+1)); fi; }
LANGS="ar bg de eo es fa fr he hu id it ja ko nl pl pt ru sv tr uk vi zh_CN zh_TW"

echo "== Files in the image"
miss=""; for l in $LANGS; do [ -s /usr/share/oni-blue/i18n/translations/$l.json ] || miss="$miss $l"; done
ok "shared helper text in 23 languages${miss:+ (missing:$miss)}" "[ -z '$miss' ]"
for d in /etc/xdg/quickshell/dms-plugins/*/; do
    # A plugin that shows no words of its own (oniNotifyFocus only listens) has nothing to translate
    [ -d $d/translations ] || grep -rqE 'trFor|I18n\.tr|\bt\("' $d || continue
    n=$(ls $d/translations/*.json 2>/dev/null | wc -l)
    ok "plugin $(basename $d): $n of 23 languages" "[ $n -ge 23 ]"
done
for f in /usr/share/applications/com.onitsoga.OniBlue.*.desktop; do
    ok "$(basename $f): Name in German and Arabic" "grep -q '^Name\[de\]=' $f && grep -q '^Name\[ar\]=' $f"
done

echo; echo "== Which language wins"
S=$(mktemp -d); chmod 755 $S; mkdir -p $S/dms
en="A disk may be failing"
tr_as() { as env -u LC_ALL -u LC_MESSAGES XDG_STATE_HOME=$S "$@" $T "$en"; }
echo "{}" > $S/dms/session.json
echo "LANG=de: $(tr_as LANG=de_DE.UTF-8)"
ok "system locale German: German text" "[ \"\$(tr_as LANG=de_DE.UTF-8)\" = 'Ein Datenträger fällt vielleicht bald aus' ]"
echo '{"locale":"fr"}' > $S/dms/session.json
echo "DMS fr, LANG=de: $(tr_as LANG=de_DE.UTF-8)"
ok "DMS's Language wins over the system locale" "[ \"\$(tr_as LANG=de_DE.UTF-8)\" != \"$en\" ] && [ \"\$(tr_as LANG=de_DE.UTF-8)\" != 'Ein Datenträger fällt vielleicht bald aus' ]"
echo "{}" > $S/dms/session.json
ok "unknown language: English" "[ \"\$(tr_as LANG=xx_XX.UTF-8)\" = \"$en\" ]"
ok "no locale: English" "[ \"\$(tr_as LANG=C)\" = \"$en\" ]"
ok "Arabic reads right to left" "as env -u LC_ALL XDG_STATE_HOME=$S LANG=ar_EG.UTF-8 python3 -I -c 'import sys; sys.path.insert(0,\"/usr/share/oni-blue/i18n\"); import oni_i18n; sys.exit(0 if oni_i18n.is_rtl() else 1)'"
rm -rf $S

echo; echo "== On screen (DMS's Language setting, then a DMS restart)"
cp $SE /tmp/i18n-session.bak
setlang() {
    jq --arg l "$1" '.locale = $l' /tmp/i18n-session.bak > $SE.new && cat $SE.new > $SE; rm -f $SE.new
    as systemctl --user restart dms.service
    for i in $(seq 30); do as dms ipc call oniLauncher status >/dev/null 2>&1 && break; sleep 1; done; sleep 3
}
shots() {
    as oni-launcher toggle >/dev/null 2>&1; sleep 1.5; as timeout 30 grim $O/i18n-$1-launcher.png; as oni-launcher close >/dev/null 2>&1; sleep 0.6
    as sh -c '/usr/libexec/oni-blue/wallpapers >/dev/null 2>&1 &'; sleep 4; as timeout 30 grim $O/i18n-$1-wallpapers.png
    as hyprctl dispatch closewindow 'class:^(com\.onitsoga\.OniBlue\.Wallpapers|oni-wallpapers)$' >/dev/null 2>&1
    pkill -u oni -f 'oni-blue/wallpapers' 2>/dev/null; sleep 1
}
for l in de ar; do
    setlang $l
    ok "DMS runs with Language $l" "[ \"\$(jq -r .locale $SE)\" = $l ] && as dms ipc call oniLauncher status"
    shots $l
done
cat /tmp/i18n-session.bak > $SE; as systemctl --user restart dms.service; sleep 5
ok "oni's own Language setting is back" "cmp -s /tmp/i18n-session.bak $SE || [ \"\$(jq -r .locale $SE)\" = \"\$(jq -r .locale /tmp/i18n-session.bak)\" ]"
echo "  (look at i18n-de-*.png: German text; i18n-ar-*.png: Arabic, right to left)"

echo; echo "RESULT: $PASS passed, $FAILS failed"
sync
