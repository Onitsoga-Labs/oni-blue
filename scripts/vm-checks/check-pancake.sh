#!/bin/bash
# Test VM only (account oni/oni). PancakeSlicer's CLI and MCP server through
# pancakeslicer-cli (/usr/libexec/oni-blue/bin; docs/MAINTAINING.md -> 3D printing): the
# message when the app is missing, a look-alike in ~/Downloads left alone, the bundled CLI,
# an MCP session that slices a cube and downloads the G-code, and the AppImage unmounted
# after every run, even after kill -9.
# Needs PancakeSlicer's AppImage: output/vmshare/appimages/pancakeslicer.appimage when it's
# there, else the newest release from GitHub (about 220 MB). Run by
# scripts/vm-checks/run.sh pancake. Writes /mnt/oniout/check-pancake.txt.
O=/mnt/oniout
exec > $O/check-pancake.txt 2>&1
R=/run/user/1000; H=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R HOME=$H DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus \
    PATH=/usr/local/bin:/usr/bin:/bin:/usr/libexec/oni-blue/bin "$@"; }
if ! ls $H/AppImages/[Pp]ancake[Ss]licer*.[Aa]pp[Ii]mage >/dev/null 2>&1; then
    as mkdir -p $H/AppImages
    if [ -f $O/appimages/pancakeslicer.appimage ]; then
        as cp $O/appimages/pancakeslicer.appimage $H/AppImages/pancakeslicer.appimage
    else
        arch=$(uname -m); [ "$arch" = aarch64 ] && arch=arm64
        url=$(curl -fsSL https://api.github.com/repos/ZimengXiong/PancakeSlicer/releases/latest | python3 -c \
            "import json,sys; print(next(a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if a['name'].endswith('-linux-$arch.AppImage')))")
        echo "      downloading $url"
        as timeout 300 curl -fsSL -o $H/AppImages/.pancakeslicer.part "$url" \
            && as mv $H/AppImages/.pancakeslicer.part $H/AppImages/pancakeslicer.appimage
    fi
    as chmod +x $H/AppImages/pancakeslicer.appimage
fi
as bash $O/check-pancake/as-oni.sh
