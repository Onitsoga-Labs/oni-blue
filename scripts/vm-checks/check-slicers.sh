#!/bin/bash
# Test VM only (account oni/oni). AI agents, MCP servers and scripts slice with the 3D
# printing apps' Flatpaks through prusa-slicer, orca-slicer, bambu-studio, CuraEngine and
# openscad (/usr/libexec/oni-blue/flatpak-cli; docs/MAINTAINING.md -> 3D printing):
# models and output in /tmp, in a folder with a space and in the home folder, with no
# display, and from a process started the way a desktop app starts an MCP server.
# The first run installs the five apps from Flathub for oni (a few minutes); run it again
# if that hit the time limit. Run by scripts/vm-checks/run.sh slicers.
# Writes /mnt/oniout/check-slicers.txt.
O=/mnt/oniout
exec > $O/check-slicers.txt 2>&1
R=/run/user/1000; H=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R HOME=$H DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus \
    PATH=/usr/local/bin:/usr/bin:/bin:/usr/libexec/oni-blue/bin "$@"; }
apps="com.prusa3d.PrusaSlicer com.orcaslicer.OrcaSlicer com.bambulab.BambuStudio com.ultimaker.cura org.openscad.OpenSCAD"
missing=$(for a in $apps; do as flatpak info "$a" >/dev/null 2>&1 || echo "$a"; done)
if [ -n "$missing" ]; then
    echo "      installing for oni: $(echo $missing)"
    # shellcheck disable=SC2086
    as timeout 420 flatpak install -y --noninteractive --user flathub $missing >/dev/null 2>&1
fi
# A folder under /mnt, which links to /var/mnt (the wrapper shares it as /mnt/...)
mkdir -p /var/mnt/slicetest && chown oni: /var/mnt/slicetest
as bash $O/check-slicers/as-oni.sh
rm -rf /var/mnt/slicetest
