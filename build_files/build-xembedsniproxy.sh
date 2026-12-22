#!/usr/bin/env bash
# Build KDE's xembedsniproxy: it shows old X11 apps' tray icons (the XEmbed tray, used by
# Wine, Java and GTK 2/3 status icons) in DMS's tray (StatusNotifierItem). Fedora ships
# it only inside all of plasma-workspace, so we build just its folder from Plasma's
# source. Runs in a throwaway builder stage; only the program and its licenses reach the
# image. Its libraries (kf6-kcoreaddons, kcrash, kdbusaddons, kwindowsystem) are in
# packages.txt. docs/MAINTAINING.md -> Tray for old X11 apps.
set -euo pipefail

PLASMA_TAG=v6.8.4                                        # match Fedora's plasma-workspace
PLASMA_COMMIT=11d97cc50dbfdbaead5b41d2145e26e1e4735d6f   # what the tag points at

mkdir -p /etc/dnf/libdnf5.conf.d
printf '[main]\nretries=10\ntimeout=120\nminrate=100\nkeepcache=1\n' > /etc/dnf/libdnf5.conf.d/90-oni-build.conf
for i in 1 2 3; do
  dnf5 -y install git cmake ninja-build gcc-c++ extra-cmake-modules qt6-qtbase-devel \
    kf6-kdbusaddons-devel kf6-kwindowsystem-devel kf6-kcoreaddons-devel kf6-kcrash-devel \
    libxcb-devel xcb-util-devel xcb-util-image-devel xcb-util-wm-devel libXtst-devel libX11-devel \
    && break
  [ "$i" = 3 ] && exit 1
  echo "dnf install failed (try $i of 3), waiting 60 s"; sleep 60
done

# The pinned commit, not the tag (a moved tag can't change what we build). KDE's own server,
# then its GitHub mirror: invent.kde.org answered GitHub's builders with 403 (2026-12-22).
for i in 1 2 3 4; do
  for src in https://invent.kde.org/plasma/plasma-workspace.git https://github.com/KDE/plasma-workspace.git; do
    rm -rf /tmp/p
    git init -q /tmp/p && git -C /tmp/p fetch -q --depth 1 "$src" "$PLASMA_COMMIT" \
      && git -C /tmp/p checkout -q FETCH_HEAD && break 2
  done
  [ "$i" = 4 ] && exit 1
  sleep 5
done
[ "$(git -C /tmp/p rev-parse HEAD)" = "$PLASMA_COMMIT" ]

# Plasma builds it as part of the whole tree: give it the two files it takes from there
# (c_ptr.h, and config-workspace.h for its version string) and a small top CMakeLists.
B=/tmp/b
mkdir -p "$B"
cp -r /tmp/p/xembed-sni-proxy /tmp/p/c_ptr.h "$B/"
cat > "$B/CMakeLists.txt" <<EOF
cmake_minimum_required(VERSION 3.16)
project(xembedsniproxy LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH \${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQtDeclareLoggingCategory)
include(ECMConfiguredInstall)
include(FeatureSummary)
find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui)
find_package(KF6 REQUIRED COMPONENTS DBusAddons WindowSystem CoreAddons Crash)
find_package(X11 REQUIRED)
set(PROJECT_VERSION ${PLASMA_TAG#v})
file(WRITE \${CMAKE_BINARY_DIR}/config-workspace.h "#define WORKSPACE_VERSION_STRING \\"${PLASMA_TAG#v}\\"\\n")
include_directories(\${CMAKE_BINARY_DIR})
add_subdirectory(xembed-sni-proxy)
EOF
# Oni Blue patch (2026-12-04): a click on a Java tray icon (JDownloader and every other
# Java app) did nothing. In Direct mode the proxy sends the press and release to the
# icon's top window, but Java listens on a child window inside it (the TrayIcon canvas),
# and a sent X event doesn't reach children. Send it to the deepest child under the click
# point instead, with coordinates in that window, and the button held in the release's
# state, as a real click has. Icons with no child window get it exactly as before.
# Same idea as KDE bug 498824 (Java tray icons ignore clicks), unfixed upstream.
python3 - "$B/xembed-sni-proxy/sniproxy.cpp" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
def rep(a, b, n=1):
    global s
    if s.count(a) != n:
        sys.exit(f"xembedsniproxy patch: upstream changed, port it ({a[:60]!r} x{s.count(a)})")
    s = s.replace(a, b)
rep("""    // mouse down
    if (m_injectMode == Direct) {""", """    // Oni Blue: the deepest child window under the click point gets the click (Java listens
    // on a child of the icon window; a sent event doesn't reach children)
    xcb_window_t target = m_windowId;
    int16_t targetX = static_cast<int16_t>(clickPoint.x()), targetY = static_cast<int16_t>(clickPoint.y());
    for (int depth = 0; m_injectMode == Direct && depth < 8; ++depth) {
        UniqueCPointer<xcb_translate_coordinates_reply_t> here(
            xcb_translate_coordinates_reply(c, xcb_translate_coordinates(c, target, target, targetX, targetY), nullptr));
        if (!here || here->child == XCB_NONE) {
            break;
        }
        UniqueCPointer<xcb_translate_coordinates_reply_t> inChild(
            xcb_translate_coordinates_reply(c, xcb_translate_coordinates(c, target, here->child, targetX, targetY), nullptr));
        if (!inChild) {
            break;
        }
        target = here->child;
        targetX = inChild->dst_x;
        targetY = inChild->dst_y;
    }

    // mouse down
    if (m_injectMode == Direct) {""")
rep("""        event->event = m_windowId;""", """        event->event = target;""", 2)
rep("""        event->event_x = static_cast<int16_t>(clickPoint.x());
        event->event_y = static_cast<int16_t>(clickPoint.y());""", """        event->event_x = targetX;
        event->event_y = targetY;""", 2)
rep("""        xcb_send_event(c, false, m_windowId, XCB_EVENT_MASK_BUTTON_PRESS, (char *)event);""",
    """        xcb_send_event(c, false, target, XCB_EVENT_MASK_BUTTON_PRESS, (char *)event);""")
rep("""        xcb_send_event(c, false, m_windowId, XCB_EVENT_MASK_BUTTON_RELEASE, (char *)event);""",
    """        event->state = mouseButton <= 5 ? static_cast<uint16_t>(1 << (7 + mouseButton)) : 0; // the button is down until this release
        xcb_send_event(c, false, target, XCB_EVENT_MASK_BUTTON_RELEASE, (char *)event);""")
open(p, "w").write(s)
print("xembedsniproxy: Java click patch applied")
PY
cmake -S "$B" -B "$B/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
ninja -C "$B/build"

mkdir -p /out/licenses
install -m 0755 "$B/build/xembed-sni-proxy/xembedsniproxy" /out/xembedsniproxy
# Its files are LGPL-2.1-or-later, GPL-2.0-or-later and GPL-2.0-only OR GPL-3.0-only
for l in LGPL-2.1-or-later GPL-2.0-or-later GPL-2.0-only GPL-3.0-only LicenseRef-KDE-Accepted-GPL; do
  cp "/tmp/p/LICENSES/$l.txt" /out/licenses/
done
echo "plasma-workspace $PLASMA_TAG ($PLASMA_COMMIT), xembed-sni-proxy/" > /out/licenses/SOURCE
/out/xembedsniproxy --version >/dev/null 2>&1 || true   # needs X to run; built is enough here
