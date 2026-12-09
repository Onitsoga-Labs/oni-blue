#!/bin/bash
# vm-timeout: 2700
# Test VM only (account oni/oni). `ujust blender-gpu` (owner, 2026-12-09), end to end as oni:
# the toolbox container, Fedora's packages, blender.org's download, the launcher entry,
# Blender rendering a frame with Cycles and opening its window on the desktop, the update
# (and that it never deletes an open Blender's files), the daily timer, and remove.
# The VM has no AMD or Intel card, so this takes the Intel path
# (ONI_BLENDER_GPU_VENDOR=intel) and Blender renders on the processor.
# Downloads about 1.5 GB. Run by scripts/vm-checks/run.sh blender. Writes
# /mnt/oniout/check-blender.txt, blender-*.txt and blender-window.png.
O=/mnt/oniout
exec > $O/check-blender.txt 2>&1
R=/run/user/1000; H=/var/home/oni; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }
G=/usr/libexec/oni-blue/blender-gpu
ROOT=$H/.local/share/oni-blue/blender
APP=$H/.local/share/applications/blender.desktop

echo "== versions"; rpm -q toolbox podman; date; note "$(df -h $H | tail -1)"
ok "ujust has blender-gpu" "just --justfile /usr/share/oni-blue/just/oni-blue.just --list | grep -q '^ *blender-gpu'"
ok "the daily update timer is on for oni" "systemctl --user -M oni@ is-enabled -q oni-blender-gpu-update.timer"
as $G remove >/dev/null 2>&1

echo; echo "== Install (Intel path)"
t0=$(date +%s)
as env ONI_BLENDER_GPU_VENDOR=intel timeout 2400 $G install > $O/blender-install.txt 2>&1; rc=$?
note "exit $rc after $(( $(date +%s) - t0 ))s; last lines:"; tail -8 $O/blender-install.txt | sed 's/^/      | /'
ok "install: exit 0" "[ $rc = 0 ]"
ok "Blender is in place" "[ -x $ROOT/current/blender ]"
ver=$(readlink $ROOT/current); note "Blender $ver"
note "sizes: container $(as podman ps -a --size --filter name=oni-blender --format '{{.Size}}'), Blender $(du -sh $ROOT/$ver | cut -f1)"
ok "the container has Intel's compute runtime and Level Zero" "as toolbox run -c oni-blender rpm -q intel-compute-runtime oneapi-level-zero"
ok "it says Blender renders on the processor here" "grep -q 'processor' $O/blender-install.txt"
as /usr/libexec/oni-blue/container-apps
note "$(tr '\n' ' ' < $APP 2>&1 | cut -c1-400)"
ok "the launcher has Blender (GPU rendering)" "grep -qx 'Name=Blender (GPU rendering)' $APP"
ok "…started through the toolbox, with the 3D mouse socket" "grep -q '^Exec=toolbox run -c oni-blender env SPNAV_SOCKET=/run/host/run/spnav.sock ' $APP"
ok "…with Blender's icon" "i=\$(sed -n 's/^Icon=//p' $APP); [ -s \"\$i\" ]"
ok "…and its window class, for the dock" "grep -qx 'StartupWMClass=blender' $APP"

echo; echo "== Render a frame with Cycles"
rm -f $H/oni-blender-check.png
py="import bpy; s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=8; s.render.resolution_x=320; s.render.resolution_y=180; s.render.resolution_percentage=100; s.render.filepath='$H/oni-blender-check.png'; bpy.ops.render.render(write_still=True); print('ONI-RENDERED')"
as timeout 600 toolbox run -c oni-blender $ROOT/current/blender -b --factory-startup --python-expr "$py" > $O/blender-render.txt 2>&1
tail -4 $O/blender-render.txt | sed 's/^/      | /'
ok "Blender renders a frame in the container" "grep -q ONI-RENDERED $O/blender-render.txt && [ -s $H/oni-blender-check.png ]"
cp $H/oni-blender-check.png $O/blender-render.png 2>/dev/null

echo; echo "== Open it on the desktop, as the launcher does"
# The VM's OpenGL (virgl) gives Blender EGL_BAD_MATCH, and Blender then falls back to
# Vulkan (Blender issue 167536 on Hyprland). Mesa's software OpenGL here; a real card's
# OpenGL needs nothing.
exe=$(sed -n 's/^Exec=//p' $APP | sed 's/ %f$//; s/ env / env LIBGL_ALWAYS_SOFTWARE=1 /')
as bash -c "cd ~ && exec $exe" > $O/blender-window.txt 2>&1 &
for _ in $(seq 1 60); do as hyprctl clients -j 2>/dev/null | grep -q '"class": "blender"' && break; sleep 2; done
ok "Blender's window opens (class blender)" "as hyprctl clients -j | grep -q '\"class\": \"blender\"'"
sleep 8; as timeout 30 grim $O/blender-window.png && note "screenshot blender-window.png"
tail -5 $O/blender-window.txt | sed 's/^/      | /'
# An update while it's open keeps the open version's files, and remove refuses
as $G remove > $O/blender-remove-open.txt 2>&1; rc=$?
ok "remove refuses while Blender is open" "[ $rc = 1 ] && grep -q 'still open' $O/blender-remove-open.txt && [ -x $ROOT/current/blender ]"
pkill -u oni -f "$ROOT/"; sleep 3
ok "Blender closed" "! pgrep -f '$ROOT/'"

echo; echo "== Status and update"
as $G status > $O/blender-status.txt 2>&1; cat $O/blender-status.txt | sed 's/^/      | /'
ok "status names the version" "grep -q \"$ver\" $O/blender-status.txt"
as timeout 900 $G update > $O/blender-update.txt 2>&1; rc=$?
tail -3 $O/blender-update.txt | sed 's/^/      | /'
ok "update: exit 0, still $ver" "[ $rc = 0 ] && [ \"\$(readlink $ROOT/current)\" = '$ver' ]"
systemctl --user -M oni@ start oni-blender-gpu-update.service
for _ in $(seq 1 180); do systemctl --user -M oni@ -q is-active oni-blender-gpu-update.service || break; sleep 5; done
note "timer's run: $(systemctl --user -M oni@ show -p Result -p ExecMainStatus oni-blender-gpu-update.service | tr '\n' ' ')"
ok "the daily update runs as a service" "[ \"\$(systemctl --user -M oni@ show -p Result --value oni-blender-gpu-update.service)\" = success ]"

echo; echo "== Remove"
as mkdir -p $H/.config/blender/oni-check; as touch $H/.config/blender/oni-check/keep
as $G remove > $O/blender-remove.txt 2>&1; rc=$?
cat $O/blender-remove.txt | sed 's/^/      | /'
ok "remove: exit 0" "[ $rc = 0 ]"
ok "the container is gone" "! as podman container exists oni-blender"
ok "Blender's files are gone" "[ ! -e $ROOT ]"
ok "the launcher entry is gone" "[ ! -e $APP ]"
ok "Blender's settings stay" "[ -e $H/.config/blender/oni-check/keep ]"
as rm -rf $H/.config/blender/oni-check $H/oni-blender-check.png

echo; echo "RESULT: $P passed, $F failed"
