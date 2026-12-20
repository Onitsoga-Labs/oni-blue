#!/usr/bin/env bash
# Inside the container (render.sh runs it under dbus-run-session): one headless mutter,
# then each scene in a fresh home.
set -u
# DMS 2.2 keeps its shell inside /usr/bin/dms: DMS unpacks it (as nobody, it refuses root)
mkdir -p -m 700 /tmp/u; chown nobody /tmp/u
setpriv --reuid=nobody --regid=nobody --clear-groups env HOME=/tmp/u XDG_RUNTIME_DIR=/tmp/u dms doctor >/dev/null 2>&1
rm -rf /tmp/r; cp -r /tmp/u/dms-shell/*/ /tmp/r; chmod -R u+w /tmp/r
mkdir -p /tmp/r/oni /work/bin
cp /plugin/TitleBarsTab.qml /tmp/r/oni/
cp /mock/render.qml /tmp/r/render.qml
cp /mock/bin-hyprctl /work/bin/hyprctl
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 $XDG_RUNTIME_DIR /tmp/mh
HOME=/tmp/mh mutter --headless --wayland --virtual-monitor 1600x1200 > /tmp/mutter.log 2>&1 &
for i in $(seq 1 40); do ls /tmp/.X11-unix/X* >/dev/null 2>&1 && break; sleep 0.25; done
export DISPLAY=:$(ls /tmp/.X11-unix | head -1 | tr -d X)
for i in $(seq 1 20); do ls $XDG_RUNTIME_DIR/.mutter-Xwaylandauth.* >/dev/null 2>&1 && break; sleep 0.25; done
export XAUTHORITY=$(ls $XDG_RUNTIME_DIR/.mutter-Xwaylandauth.* 2>/dev/null | head -1)
for scene in $SCENES; do
    rm -rf /tmp/home; cp -r /etc/skel /tmp/home; cp /work/skel-hyprbars-user.txt /tmp/home/.config/hypr/hyprbars-user.txt
    H=/tmp/home; U=$H/.config/hypr/hyprbars-user.txt; S=$H/.config/hypr/hyprbars-style.txt
    mkdir -p $H/.local/share/applications $H/.local/state/dms
    printf "[Desktop Entry]\nType=Application\nName=Firefox\nExec=true\nIcon=firefox\nStartupWMClass=org.mozilla.firefox\n" > $H/.local/share/applications/org.mozilla.firefox.desktop
    case $scene in
        shared) printf "org.quickshell\tnobar\tWallpapers\norg.gimp.GIMP\tnobar\norg.kde.krita\tbar\n" >> $U ;;
        off) printf "org.gnome.Nautilus\tnobar\n" >> $U; printf "enabled=0\nall=0\nside=right\n" > $S ;;
        buttons) printf "enabled=1\nall=1\nside=left\n" > $S; printf "x\tclose\n+\tmaximize\nf\tfullscreen\n" > $H/.config/hypr/hyprbars-buttons.txt ;;
        light) echo "{\"isLightMode\": true}" > $H/.local/state/dms/session.json ;;
    esac
    HOME=$H XDG_CONFIG_HOME= XDG_STATE_HOME= XDG_DATA_HOME= XDG_RUNTIME_DIR=/tmp \
    PATH=/work/bin:$PATH ONI_HYPRBARS_DEFAULTS=/work/defaults.txt FAKE_CLIENTS=/mock/scenes/$scene.json \
    QT_QPA_PLATFORM=xcb SCENE=$scene OUT=/out/titlebars-$scene.png \
        timeout 60 dms qs -p /tmp/r/render.qml > /tmp/log-$scene.txt 2>&1
    grep -E "saved|render|/oni/|TitleBars|hyprbars" /tmp/log-$scene.txt | head -${LOGLINES:-15}
    echo "rendered titlebars-$scene.png"
done
