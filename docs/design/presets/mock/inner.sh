#!/usr/bin/env bash
# Inside the container (render.sh runs it under dbus-run-session): one headless mutter,
# then each scene in a fresh home made from the image's /etc/skel.
set -u
# DMS 2.2 keeps its shell inside /usr/bin/dms: DMS unpacks it (as nobody, it refuses root)
mkdir -p -m 700 /tmp/u; chown nobody /tmp/u
setpriv --reuid=nobody --regid=nobody --clear-groups env HOME=/tmp/u XDG_RUNTIME_DIR=/tmp/u dms doctor >/dev/null 2>&1
rm -rf /tmp/r; cp -r /tmp/u/dms-shell/*/ /tmp/r; chmod -R u+w /tmp/r
mkdir -p /tmp/r/oni
cp /etc/xdg/quickshell/dms-plugins/oniPresets/PresetsTab.qml /tmp/r/oni/
cp /mock/render.qml /tmp/r/render.qml
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 $XDG_RUNTIME_DIR /tmp/mh
HOME=/tmp/mh mutter --headless --wayland --virtual-monitor 1600x1400 > /tmp/mutter.log 2>&1 &
for i in $(seq 1 40); do ls /tmp/.X11-unix/X* >/dev/null 2>&1 && break; sleep 0.25; done
export DISPLAY=:$(ls /tmp/.X11-unix | head -1 | tr -d X)
for i in $(seq 1 20); do ls $XDG_RUNTIME_DIR/.mutter-Xwaylandauth.* >/dev/null 2>&1 && break; sleep 0.25; done
export XAUTHORITY=$(ls $XDG_RUNTIME_DIR/.mutter-Xwaylandauth.* 2>/dev/null | head -1)
for scene in $SCENES; do
    rm -rf /tmp/home; cp -r /etc/skel /tmp/home; H=/tmp/home
    mkdir -p $H/.local/state/oni-blue $H/.local/state/dms
    python3 - "$H/.config/dms/plugin_settings.json" <<'P'
import json,sys
d=json.load(open(sys.argv[1])); d["oniPresets"]={"enabled": True}; json.dump(d,open(sys.argv[1],"w"))
P
    st() { printf '{"keys":"%s","gestures":"%s","scroll":"%s","cmdCopy":%s,"owned":[]}\n' "$@" > $H/.local/state/oni-blue/presets.json; }
    loc=
    case $scene in
        mac) st mac mac mac true ;;
        draft) st windows default gnome false ;;
        mixed) st gnome windows windows false ;;
        de) st mac windows mac false; loc=de_DE ;;
        ar) st gnome windows mac false; loc=ar ;;
    esac
    [ -n "$loc" ] && echo "{\"locale\": \"$loc\"}" > $H/.local/state/dms/session.json
    HOME=$H XDG_CONFIG_HOME= XDG_STATE_HOME= XDG_DATA_HOME= XDG_RUNTIME_DIR=/tmp \
    PATH=/work/bin:$PATH QT_QPA_PLATFORM=xcb SCENE=$scene OUT=/out/presets-$scene.png \
        timeout -k 5 60 dms qs -p /tmp/r/render.qml > /tmp/log-$scene.txt 2>&1
    grep -E "saved|render|/oni/|Presets|qml:.*(Error|error|undefined|TypeError)" /tmp/log-$scene.txt | head -${LOGLINES:-20}
    echo "rendered presets-$scene.png"
done
