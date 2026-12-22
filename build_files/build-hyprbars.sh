#!/usr/bin/env bash
# Build the hyprbars plugin (title bars) against the exact Hyprland in the image.
# No Fedora repo ships it, and a plugin only loads in the Hyprland version it was
# built for. Runs in a throwaway builder stage; only the .so reaches the image.
set -euo pipefail

# Slow mirrors (COPR's pulp server): wait and retry instead of failing the build
# (2026-12-02: CI and a local build failed on "All mirrors were tried"). Build only.
mkdir -p /etc/dnf/libdnf5.conf.d
printf '[main]\nretries=10\ntimeout=120\nminrate=100\nkeepcache=1\n' > /etc/dnf/libdnf5.conf.d/90-oni-build.conf
# A whole install tries 3 times, a minute apart; downloaded packages are kept between tries
dnf_install() { local i; for i in 1 2 3; do dnf5 -y install "$@" && return 0; echo "dnf install failed (try $i of 3), waiting 60 s"; sleep 60; done; return 1; }

source /ctx/hyprland-pins.sh   # exact Hyprland and hyprland-plugins (pinned, owner 2026-12-02)

dnf5 -y install dnf5-plugins
dnf5 -y copr enable nett00n/hyprland
DEVEL=()
for p in "${HYPR_RPMS[@]}"; do DEVEL+=("${p%%-*}-devel-${p#*-}"); done   # hyprland-devel-0.57.2-4.fc45
hypr_pins_available "${HYPR_RPMS[@]}" "${DEVEL[@]}"
dnf_install "${HYPR_RPMS[@]}" "${DEVEL[@]}" git cmake gcc-c++ pkgconf-pkg-config python3 \
  libdrm-devel libinput-devel systemd-devel pixman-devel wayland-devel libxkbcommon-devel \
  pango-devel cairo-devel
rpm -q "${HYPR_RPMS[@]}" "${DEVEL[@]}"   # exactly the pins, nothing newer

HYPR_VER="$(rpm -q --qf '%{VERSION}' hyprland)"        # e.g. 0.57.2
TAG="v${HYPR_VER%.*}.0"                                 # plugins tag per minor: v0.57.0
[ "$TAG" = "$HYPR_PLUGINS_TAG" ] || {
  echo "FAIL: Hyprland $HYPR_VER needs hyprland-plugins $TAG, but the pin is $HYPR_PLUGINS_TAG (build_files/hyprland-pins.sh)" >&2; exit 1; }
echo "Hyprland $HYPR_VER -> hyprland-plugins $TAG at $HYPR_PLUGINS_COMMIT"

# The pinned commit, not the tag (a moved tag can't change what we build). Tries again
# on a passing GitHub error (see build.sh).
for i in 1 2 3 4; do
  rm -rf /tmp/hp
  git init -q /tmp/hp && git -C /tmp/hp fetch -q --depth 1 https://github.com/hyprwm/hyprland-plugins "$HYPR_PLUGINS_COMMIT" \
    && git -C /tmp/hp checkout -q FETCH_HEAD && break
  [ "$i" = 4 ] && exit 1
  sleep 5
done
[ "$(git -C /tmp/hp rev-parse HEAD)" = "$HYPR_PLUGINS_COMMIT" ] || {
  echo "FAIL: hyprland-plugins is not at the pinned commit $HYPR_PLUGINS_COMMIT" >&2; exit 1; }

# Oni Blue patch 1: bars only on windows that don't draw their own title bar.
# Decided per window from what the app asks for, and kept up to date:
#   Wayland: xdg-decoration (server-side = bar, client-side = none), else KDE's
#     server-decoration protocol (server = bar), else none (GTK, libadwaita,
#     Chromium, Electron never ask: they draw their own).
#   X11: none for menus, splashes and tooltips (Hyprland's "no border" trait) and
#     for apps whose Motif hints ask for no title bar; a bar for the rest.
# Re-checked every time the window draws, so an app that asks late, or switches
# (a browser's "use system title bar" setting), gets the right answer at once. The
# Wayland check is a short loop; the X11 Motif hint is read once per rules update.
# A hyprbars:no_bar window rule (the Title bars plugin, hyprbars-toggle) still wins.
DECO=/tmp/hp/hyprbars/barDeco.cpp
DHPP=/tmp/hp/hyprbars/barDeco.hpp
grep -q '^#include "barDeco.hpp"$' "$DECO"
grep -q '^    m_hidden            = false;$' "$DECO"
grep -q '^        m_hidden = truthy(PWINDOW->m_ruleApplicator->m_otherProps.props.at(g_pGlobalState->nobarRuleIdx)->effect);$' "$DECO"
grep -q '^    if (m_hidden || !validMapped(m_pWindow) || !ENABLED)$' "$DECO"
grep -q '^    bool                       m_hidden             = false;$' "$DHPP"
python3 - "$DECO" "$DHPP" <<'PY'
import sys
deco, hpp = sys.argv[1], sys.argv[2]
h = open(hpp).read()
h = h.replace('    bool                       m_hidden             = false;\n',
              '    bool                       m_hidden             = false;\n'
              '    // Oni Blue: the no_bar rule, if one applies (it wins), and the X11 Motif hint\n'
              '    std::optional<bool>        m_oniRule;\n'
              '    bool                       m_oniX11NoFrame      = false;\n', 1)
open(hpp, 'w').write(h)

s = open(deco).read()
# XDGShell.hpp before barDeco.hpp, which includes it too: only its first include opens it up.
# The standard headers come first, so theirs stay as they are.
helper = r"""#include <algorithm>
#include <any>
#include <array>
#include <chrono>
#include <functional>
#include <map>
#include <memory>
#include <optional>
#include <sstream>
#include <string>
#include <unordered_map>
#include <vector>
#define private public
#include <hyprland/src/protocols/XDGShell.hpp>
#undef private
#include "barDeco.hpp"

#define private public
#include <hyprland/src/protocols/XDGDecoration.hpp>
#include <hyprland/src/protocols/ServerDecorationKDE.hpp>
#include <hyprland/src/desktop/view/window/X11Backend.hpp>
#include <hyprland/src/xwayland/XWayland.hpp>
#undef private
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>

// Oni Blue: does an X11 window's _MOTIF_WM_HINTS ask for no title bar? Read once per
// rules update (a quick round trip on Hyprland's own XWM connection), not per frame.
static bool oniX11NoFrame(PHLWINDOW w) {
#ifndef NO_XWAYLAND
    if (!w || !w->backend().isX11() || !g_pXWayland || !g_pXWayland->m_wm)
        return false;
    const auto* BE = dynamic_cast<const Desktop::View::CX11Backend*>(&w->backend());
    if (!BE)
        return false;
    const auto XS = BE->m_xwaylandSurface.lock();
    const auto C  = g_pXWayland->m_wm->getConnection();
    const auto IT = HYPRATOMS.find("_MOTIF_WM_HINTS");
    if (!XS || !C || IT == HYPRATOMS.end() || !IT->second)
        return false;
    const auto COOKIE = xcb_get_property(C, 0, XS->m_xID, IT->second, XCB_ATOM_ANY, 0, 5);
    auto*      reply  = xcb_get_property_reply(C, COOKIE, nullptr);
    if (!reply)
        return false;
    bool noTitle = false;
    // flags, functions, decorations, input mode, status; MWM_HINTS_DECORATIONS = 2
    if (reply->format == 32 && xcb_get_property_value_length(reply) >= 12) {
        const auto* V = static_cast<const uint32_t*>(xcb_get_property_value(reply));
        if (V[0] & 2) {
            const bool ALL   = V[2] & 1; // MWM_DECOR_ALL: every decoration except those listed
            const bool TITLE = V[2] & 8; // MWM_DECOR_TITLE
            noTitle          = ALL ? TITLE : !TITLE;
        }
    }
    free(reply);
    return noTitle;
#else
    return false;
#endif
}

// True when the window draws its own title bar, or shouldn't have one (Oni Blue). was: the
// answer so far, kept while a window closes: its app may have taken its toplevel away already.
// m_decorations is keyed by each app's toplevel resource, and an entry can outlive it (an app
// that quits without cleaning up), so a key is only ever compared, never followed: following
// one crashed Hyprland on 2026-12-22 (scripts/vm-checks/check-titlebar-close.sh).
static bool oniDrawsOwnTitleBar(PHLWINDOW w, bool x11NoFrame, bool was) {
    if (!w)
        return false;
    if (w->backend().isX11())
        return x11NoFrame || w->backend().traits().suggestsNoBorder;
    const auto SURF = w->backend().surface();
    if (!SURF)
        return was;
    if (PROTO::xdgDecoration && PROTO::xdgShell) {
        SP<CXDGToplevelResource> top;
        for (auto& t : PROTO::xdgShell->m_toplevels) {
            if (t && t->m_owner && t->m_owner->m_surface.lock() == SURF) {
                top = t;
                break;
            }
        }
        if (!top || !top->m_resource || !top->m_resource->resource())
            return was;
        const auto IT = PROTO::xdgDecoration->m_decorations.find(top->m_resource->resource());
        if (IT != PROTO::xdgDecoration->m_decorations.end() && IT->second)
            return IT->second->mostRecentlyRequested == ZXDG_TOPLEVEL_DECORATION_V1_MODE_CLIENT_SIDE;
    }
    if (PROTO::serverDecorationKDE) {
        for (auto& deco : PROTO::serverDecorationKDE->m_decos) {
            if (!deco || deco->m_surf != SURF)
                continue;
            return deco->m_mostRecentlyRequested != 2; // org_kde_kwin_server_decoration mode: 2 = server
        }
    }
    return true; // never asked for server-side decorations
}
"""
s = s.replace('#include "barDeco.hpp"\n', helper, 1)
s = s.replace('    m_hidden            = false;\n',
              '    m_oniRule           = std::nullopt;\n'
              '    m_oniX11NoFrame     = oniX11NoFrame(PWINDOW);\n'
              '    m_hidden            = oniDrawsOwnTitleBar(PWINDOW, m_oniX11NoFrame, m_hidden);\n', 1)
s = s.replace('        m_hidden = truthy(PWINDOW->m_ruleApplicator->m_otherProps.props.at(g_pGlobalState->nobarRuleIdx)->effect);\n',
              '        m_hidden = *(m_oniRule = truthy(PWINDOW->m_ruleApplicator->m_otherProps.props.at(g_pGlobalState->nobarRuleIdx)->effect));\n', 1)
s = s.replace('    if (m_hidden || !validMapped(m_pWindow) || !ENABLED)\n',
              '    // Oni Blue: follow what the app asks for now (no rule set): it may ask after\n'
              '    // the window opened, or switch while it runs.\n'
              '    if (!m_oniRule.has_value() && validMapped(m_pWindow)) {\n'
              '        const bool OWN = oniDrawsOwnTitleBar(m_pWindow.lock(), m_oniX11NoFrame, m_hidden);\n'
              '        if (OWN != m_hidden) {\n'
              '            m_hidden = OWN;\n'
              '            g_pDecorationPositioner->repositionDeco(this);\n'
              '            damageEntire();\n'
              '        }\n'
              '    }\n\n'
              '    if (m_hidden || !validMapped(m_pWindow) || !ENABLED)\n', 1)
open(deco, 'w').write(s)
PY
grep -q 'oniDrawsOwnTitleBar(PWINDOW, m_oniX11NoFrame, m_hidden)' "$DECO"
grep -q 'm_hidden = \*(m_oniRule = truthy' "$DECO"
grep -q 'const bool OWN = oniDrawsOwnTitleBar' "$DECO"
grep -q 'std::optional<bool>        m_oniRule;' "$DHPP"

# Oni Blue patch 2: buttons that feel like buttons. A button acts on release, only if
# the cursor is still on it (patch 5 colors it under the cursor and while held). Drag off to cancel, like any button.
# Touch keeps the old instant action (touch-up only reaches a bar mid-drag).
HPP=/tmp/hp/hyprbars/barDeco.hpp
grep -q '^    unsigned int m_iButtonHoverState = 0;$' "$HPP"
grep -q '^            // hit on close$' "$DECO"
grep -q '^void CHyprBar::handleUpEvent(Event::SCallbackInfo& info) {$' "$DECO"
grep -q '^    if (g_pGlobalState->config.iconOnHover->value())$' "$DECO"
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
# 4. Which button is under a point (same layout math as doButtonPress)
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
grep -q 'int oniButtonAt' "$HPP"

# Oni Blue patch 3: big, thin button glyphs, centered. Glyphs come from Phosphor Thin
# (an icon font, installed by build.sh; the title font stays as the fallback for a
# plain letter), drawn at almost the button's size instead of 0.62 of it. Hyprland
# centers a text's whole line box, not the glyph you see, so the glyph's own box is
# measured once (the same Pango layout renderText makes) and the icon moved by the
# difference. pangocairo is linked for that measurement.
GHPP=/tmp/hp/hyprbars/globals.hpp
CML=/tmp/hp/hyprbars/CMakeLists.txt
grep -q '^    std::optional<float> m_fIconScale;$' "$GHPP"
grep -q '^                g_pHyprRenderer->renderText(button.icon, fgcol, std::round(button.size \* 0.62 \* scale), false, g_pGlobalState->config.barTextFont->value(), scaledButtonSize);$' "$DECO"
grep -q '^        const auto iconX = barBox->x + (BUTTONSRIGHT ? barBox->width - offset - scaledButtonSize / 2.0 : offset + scaledButtonSize / 2.0) - button.iconTex->m_size.x / 2.0;$' "$DECO"
grep -q '^        const auto iconY = barBox->y + barBox->height / 2.0 - button.iconTex->m_size.y / 2.0;$' "$DECO"
grep -q '^    hyprland$' "$CML"
python3 - "$DECO" "$GHPP" "$CML" <<'PY'
import sys
deco, ghpp, cml = sys.argv[1:4]
g = open(ghpp).read()
g = g.replace('    std::optional<float> m_fIconScale;\n',
              '    std::optional<float> m_fIconScale;\n'
              '    double               oniInkX = 0, oniInkY = 0; // Oni Blue: centers the glyph you see\n', 1)
open(ghpp, 'w').write(g)
c = open(cml).read()
c = c.replace('    hyprland\n', '    hyprland\n    pangocairo\n', 1)
open(cml, 'w').write(c)
s = open(deco).read()
helper = r"""#include "barDeco.hpp"

#include <pango/pangocairo.h>
#include <algorithm>

// Oni Blue: where a glyph's visible part sits in the box renderText draws it in,
// measured with the same layout renderText makes, so the button can center it.
static void oniInkOffset(const std::string& text, int px, const std::string& family, int maxWidth, double& dx, double& dy) {
    dx = dy = 0;
    PangoFontMap* fontMap = pango_cairo_font_map_get_default();
    PangoContext* context = pango_font_map_create_context(fontMap);
    PangoLayout*  layout  = pango_layout_new(context);
    g_object_unref(context);
    PangoFontDescription* fd = pango_font_description_new();
    pango_font_description_set_family_static(fd, family.c_str());
    pango_font_description_set_absolute_size(fd, px * PANGO_SCALE);
    pango_font_description_set_style(fd, PANGO_STYLE_NORMAL);
    pango_font_description_set_weight(fd, PANGO_WEIGHT_NORMAL);
    pango_layout_set_font_description(layout, fd);
    pango_layout_set_text(layout, text.c_str(), -1);
    if (maxWidth > 0) {
        pango_layout_set_width(layout, maxWidth * PANGO_SCALE);
        pango_layout_set_ellipsize(layout, PANGO_ELLIPSIZE_END);
    }
    PangoRectangle ink = {}, log = {};
    pango_layout_get_pixel_extents(layout, &ink, &log);
    const int W = std::max(log.width, ink.x + ink.width);
    const int H = std::max(log.height, ink.y + ink.height);
    if (ink.width > 0 && ink.height > 0) {
        dx = W / 2.0 - (ink.x + ink.width / 2.0);
        dy = H / 2.0 - (ink.y + ink.height / 2.0);
    }
    pango_font_description_free(fd);
    g_object_unref(layout);
}
"""
s = s.replace('#include "barDeco.hpp"\n', helper, 1)
FONT = 'std::string("Phosphor-Thin,") + std::string(g_pGlobalState->config.barTextFont->value())'
old = ('                g_pHyprRenderer->renderText(button.icon, fgcol, std::round(button.size * 0.62 * scale), false, '
       'g_pGlobalState->config.barTextFont->value(), scaledButtonSize);\n')
new = ('                g_pHyprRenderer->renderText(button.icon, fgcol, std::round(button.size * 0.95 * scale), false, ' + FONT + ', scaledButtonSize);\n'
       '            oniInkOffset(button.icon, std::round(button.size * 0.95 * scale), ' + FONT + ', scaledButtonSize, button.oniInkX, button.oniInkY);\n')
s = s.replace(old, new, 1)
s = s.replace('- button.iconTex->m_size.x / 2.0;\n        const auto iconY', '- button.iconTex->m_size.x / 2.0 + button.oniInkX;\n        const auto iconY', 1)
s = s.replace('        const auto iconY = barBox->y + barBox->height / 2.0 - button.iconTex->m_size.y / 2.0;\n',
              '        const auto iconY = barBox->y + barBox->height / 2.0 - button.iconTex->m_size.y / 2.0 + button.oniInkY;\n', 1)
open(deco, 'w').write(s)
PY
grep -q 'oniInkOffset(button.icon' "$DECO"
grep -q 'm_size.x / 2.0 + button.oniInkX;' "$DECO"
grep -q 'm_size.y / 2.0 + button.oniInkY;' "$DECO"
grep -q 'oniInkX = 0, oniInkY = 0;' "$GHPP"
grep -q '^    pangocairo$' "$CML"

# Oni Blue patch 4: bare glyphs, no button shape (owner, 2026-12-01). At rest a glyph is
# in its fg_color (DMS's text color); under the cursor it takes its bg_color (the
# button's DMS color: error, primary, tertiary), and a darker shade of it while held.
# Each look is its own texture, made once with the icon. Unfocused windows dim them.
grep -q '^        g_pHyprOpenGL->renderRect(ctx, buttonBox, color, {.round = sc<int>(std::round(scaledButtonSize / 2.0)), .roundingPower = 2.F});$' "$DECO"
grep -q '^            g_pHyprOpenGL->renderTexture(ctx, button.iconTex, pos, {.a = a});$' "$DECO"
python3 - "$DECO" "$GHPP" <<'PY'
import sys
deco, ghpp = sys.argv[1:3]
g = open(ghpp).read()
g = g.replace('    double               oniInkX = 0, oniInkY = 0; // Oni Blue: centers the glyph you see\n',
              '    double               oniInkX = 0, oniInkY = 0; // Oni Blue: centers the glyph you see\n'
              '    SP<Render::ITexture> oniTexHover, oniTexPress;  // Oni Blue: the glyph under the cursor, and held\n', 1)
open(ghpp, 'w').write(g)
s = open(deco).read()
s = s.replace('        g_pHyprOpenGL->renderRect(ctx, buttonBox, color, {.round = sc<int>(std::round(scaledButtonSize / 2.0)), .roundingPower = 2.F});\n',
              '        (void)color; // Oni Blue: bare glyphs, no button shape\n', 1)
FONT = 'std::string("Phosphor-Thin,") + std::string(g_pGlobalState->config.barTextFont->value())'
ink = '            oniInkOffset(button.icon, std::round(button.size * 0.95 * scale), ' + FONT + ', scaledButtonSize, button.oniInkX, button.oniInkY);\n'
assert s.count(ink) == 1
s = s.replace(ink, ink +
    '            CHyprColor oniHov = button.bgcol;\n'
    '            oniHov.a          = 1.0;\n'
    '            CHyprColor oniPrs = CHyprColor(oniHov.r * 0.72, oniHov.g * 0.72, oniHov.b * 0.72, 1.0);\n'
    '            button.oniTexHover = g_pHyprRenderer->renderText(button.icon, oniHov, std::round(button.size * 0.95 * scale), false, ' + FONT + ', scaledButtonSize);\n'
    '            button.oniTexPress = g_pHyprRenderer->renderText(button.icon, oniPrs, std::round(button.size * 0.95 * scale), false, ' + FONT + ', scaledButtonSize);\n', 1)
s = s.replace('            g_pHyprOpenGL->renderTexture(ctx, button.iconTex, pos, {.a = a});\n',
    '        {\n'
    '            const bool ONIPRESS = m_iOniPressed == sc<int>(i);\n'
    '            const bool ONIHOVER = (m_iButtonHoverState & (1 << i)) != 0;\n'
    '            auto       oniTex   = (ONIPRESS && button.oniTexPress) ? button.oniTexPress : (ONIHOVER && button.oniTexHover) ? button.oniTexHover : button.iconTex;\n'
    '            g_pHyprOpenGL->renderTexture(ctx, oniTex, pos, {.a = a * ((m_bWindowHasFocus || ONIHOVER) ? 1.F : 0.55F)});\n'
    '        }\n', 1)
open(deco, 'w').write(s)
PY
grep -q '(void)color; // Oni Blue: bare glyphs' "$DECO"
grep -q 'button.oniTexPress = g_pHyprRenderer->renderText' "$DECO"
grep -q 'auto       oniTex   =' "$DECO"
grep -q 'oniTexHover, oniTexPress;' "$GHPP"

cmake -S /tmp/hp/hyprbars -B /tmp/hp/build -DCMAKE_BUILD_TYPE=Release
cmake --build /tmp/hp/build -j"$(nproc)"

mkdir -p /out
install -m 0755 /tmp/hp/build/libhyprbars.so /out/libhyprbars.so
echo "$HYPR_VER" > /out/hyprland-version
cp /tmp/hp/LICENSE /out/LICENSE
