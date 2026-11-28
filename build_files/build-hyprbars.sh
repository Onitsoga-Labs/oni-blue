#!/usr/bin/env bash
# Build the hyprbars plugin (title bars) against the exact Hyprland in the image.
# No Fedora repo ships it, and a plugin only loads in the Hyprland version it was
# built for. Runs in a throwaway builder stage; only the .so reaches the image.
set -euo pipefail

dnf5 -y install dnf5-plugins
dnf5 -y copr enable nett00n/hyprland
dnf5 -y install hyprland hyprland-devel git cmake gcc-c++ pkgconf-pkg-config python3 \
  libdrm-devel libinput-devel systemd-devel pixman-devel wayland-devel libxkbcommon-devel

HYPR_VER="$(rpm -q --qf '%{VERSION}' hyprland)"        # e.g. 0.57.2
TAG="v${HYPR_VER%.*}.0"                                 # plugins tag per minor: v0.57.0
echo "Hyprland $HYPR_VER -> hyprland-plugins $TAG"

git clone --depth 1 --branch "$TAG" https://github.com/hyprwm/hyprland-plugins /tmp/hp

# Oni Blue patch: bars only on windows that don't draw their own title bar.
# An app that asks for server-side decorations (xdg-decoration) gets a bar.
# One that asks for client-side, or never binds the protocol (GTK, libadwaita,
# Chromium, Electron), draws its own, so it gets none. A hyprbars:no_bar window
# rule (the Title bars plugin, hyprbars-toggle) still wins. X11 apps keep a bar.
DECO=/tmp/hp/hyprbars/barDeco.cpp
grep -q '^#include "barDeco.hpp"$' "$DECO"
grep -q '^    m_hidden            = false;$' "$DECO"
python3 - "$DECO" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
helper = r'''#include "barDeco.hpp"

#define private public
#include <hyprland/src/protocols/XDGDecoration.hpp>
#undef private
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>

// True when the window draws its own title bar (Oni Blue).
static bool oniDrawsOwnTitleBar(PHLWINDOW w) {
    if (!w || w->backend().isX11() || !PROTO::xdgDecoration)
        return false;
    const auto SURF = w->backend().surface();
    if (!SURF)
        return false;
    for (auto& [tl, deco] : PROTO::xdgDecoration->m_decorations) {
        if (!tl || !deco)
            continue;
        const auto TOP = CXDGToplevelResource::fromResource(tl);
        if (!TOP || !TOP->m_owner || TOP->m_owner->m_surface.lock() != SURF)
            continue;
        return deco->mostRecentlyRequested == ZXDG_TOPLEVEL_DECORATION_V1_MODE_CLIENT_SIDE;
    }
    return true; // never asked for server-side decorations
}
'''
s = s.replace('#include "barDeco.hpp"\n', helper, 1)
s = s.replace('    m_hidden            = false;\n', '    m_hidden            = oniDrawsOwnTitleBar(PWINDOW);\n', 1)
open(p, 'w').write(s)
PY
grep -q 'oniDrawsOwnTitleBar(PWINDOW)' "$DECO"
cmake -S /tmp/hp/hyprbars -B /tmp/hp/build -DCMAKE_BUILD_TYPE=Release
cmake --build /tmp/hp/build -j"$(nproc)"

mkdir -p /out
install -m 0755 /tmp/hp/build/libhyprbars.so /out/libhyprbars.so
echo "$HYPR_VER" > /out/hyprland-version
cp /tmp/hp/LICENSE /out/LICENSE
