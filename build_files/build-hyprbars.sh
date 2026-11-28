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

# Oni Blue patch 2: buttons that feel like buttons. A button lights up under the
# cursor, presses in (darker, a touch smaller) while held, and acts on release,
# only if the cursor is still on it. Drag off to cancel, like any button.
# Touch keeps the old instant action (touch-up only reaches a bar mid-drag).
HPP=/tmp/hp/hyprbars/barDeco.hpp
grep -q '^    unsigned int m_iButtonHoverState = 0;$' "$HPP"
grep -q '^            // hit on close$' "$DECO"
grep -q '^void CHyprBar::handleUpEvent(Event::SCallbackInfo& info) {$' "$DECO"
grep -q '^    if (g_pGlobalState->config.iconOnHover->value())$' "$DECO"
grep -q '^        color.a \*= a;$' "$DECO"
grep -q '^        buttonBox.round();$' "$DECO"
python3 - "$DECO" "$HPP" <<'PY'
import sys
deco, hpp = sys.argv[1], sys.argv[2]
h = open(hpp).read()
h = h.replace('    unsigned int m_iButtonHoverState = 0;\n',
              '    unsigned int m_iButtonHoverState = 0;\n\n'
              '    // Oni Blue: the button held down, or -1\n'
              '    int m_iOniPressed = -1;\n'
              '    int oniButtonAt(const Vector2D& coords);\n', 1)
open(hpp, 'w').write(h)

s = open(deco).read()
# 1. Press: remember the button instead of acting at once
s = s.replace('''            // hit on close
            Config::Supplementary::executor()->spawn(b.cmd);
            return true;''', '''            // Oni Blue: act on release (handleUpEvent); touch acts at once
            if (m_bTouchEv) {
                Config::Supplementary::executor()->spawn(b.cmd);
                return true;
            }
            m_iOniPressed = oniButtonAt(COORDS);
            damageEntire();
            return true;''', 1)
# 2. Release: act if still on the same button
s = s.replace('''void CHyprBar::handleUpEvent(Event::SCallbackInfo& info) {
''', '''void CHyprBar::handleUpEvent(Event::SCallbackInfo& info) {
    if (m_iOniPressed >= 0) {
        const int IDX = m_iOniPressed;
        m_iOniPressed = -1;
        damageEntire();
        info.cancelled   = true;
        m_bCancelledDown = false;
        m_bDragPending   = false;
        if (oniButtonAt(cursorRelativeToBar()) == IDX && IDX < sc<int>(g_pGlobalState->buttons.size()))
            Config::Supplementary::executor()->spawn(g_pGlobalState->buttons[IDX].cmd);
        return;
    }
''', 1)
# 3. Hover redraws always (not only with icon_on_hover)
s = s.replace('''    if (g_pGlobalState->config.iconOnHover->value())
        damageOnButtonHover();''', '''    damageOnButtonHover(); // Oni Blue: hover and press looks need it too''', 1)
# 4. Look: lighter under the cursor, darker and smaller while pressed
s = s.replace('''        color.a *= a;

        CBox buttonBox''', '''        // Oni Blue: hover and press feedback
        const bool ONIPRESS = m_iOniPressed == sc<int>(i);
        const bool ONIHOVER = (m_iButtonHoverState & (1 << i)) != 0;
        if (ONIPRESS) {
            color.r *= 0.70;
            color.g *= 0.70;
            color.b *= 0.70;
        } else if (ONIHOVER) {
            color.r += (1.0 - color.r) * 0.22;
            color.g += (1.0 - color.g) * 0.22;
            color.b += (1.0 - color.b) * 0.22;
        }
        color.a *= a;

        CBox buttonBox''', 1)
s = s.replace('''        buttonBox.round();

        g_pHyprOpenGL->renderRect(ctx, buttonBox''', '''        if (ONIPRESS)
            buttonBox.expand(-std::max(1.0, std::round(scaledButtonSize * 0.09)));
        buttonBox.round();

        g_pHyprOpenGL->renderRect(ctx, buttonBox''', 1)
# 5. Which button is under a point (same layout math as doButtonPress)
s += '''
// Oni Blue: index of the button under COORDS (bar-relative), or -1
int CHyprBar::oniButtonAt(const Vector2D& coords) {
    const auto BARPADDING       = g_pGlobalState->config.barPadding->value();
    const auto BARBUTTONPADDING = g_pGlobalState->config.barButtonPadding->value();
    const auto HEIGHT           = g_pGlobalState->config.barHeight->value();
    const bool BUTTONSRIGHT     = g_pGlobalState->config.barButtonsAlignment->value() != "left";
    const auto BARBUF           = Vector2D{assignedBoxGlobal().w, sc<double>(HEIGHT)};
    float      offset           = BARPADDING;
    for (size_t i = 0; i < g_pGlobalState->buttons.size(); ++i) {
        const auto& b          = g_pGlobalState->buttons[i];
        Vector2D    currentPos = Vector2D{(BUTTONSRIGHT ? BARBUF.x - BARBUTTONPADDING - b.size - offset : offset), (BARBUF.y - b.size) / 2.0}.floor();
        if (VECINRECT(coords, currentPos.x, currentPos.y, currentPos.x + b.size + BARBUTTONPADDING, currentPos.y + b.size))
            return sc<int>(i);
        offset += BARBUTTONPADDING + b.size;
    }
    return -1;
}
'''
open(deco, 'w').write(s)
PY
grep -q 'm_iOniPressed = oniButtonAt(COORDS);' "$DECO"
grep -q 'if (oniButtonAt(cursorRelativeToBar()) == IDX' "$DECO"
grep -q 'const bool ONIPRESS' "$DECO"
grep -q 'buttonBox.expand' "$DECO"
grep -q 'int oniButtonAt' "$HPP"

cmake -S /tmp/hp/hyprbars -B /tmp/hp/build -DCMAKE_BUILD_TYPE=Release
cmake --build /tmp/hp/build -j"$(nproc)"

mkdir -p /out
install -m 0755 /tmp/hp/build/libhyprbars.so /out/libhyprbars.so
echo "$HYPR_VER" > /out/hyprland-version
cp /tmp/hp/LICENSE /out/LICENSE
