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

# The pinned commit, not the tag (a moved tag can't change what we build)
for i in 1 2 3 4; do
  rm -rf /tmp/p
  git init -q /tmp/p && git -C /tmp/p fetch -q --depth 1 https://invent.kde.org/plasma/plasma-workspace.git "$PLASMA_COMMIT" \
    && git -C /tmp/p checkout -q FETCH_HEAD && break
  [ "$i" = 4 ] && exit 1
  sleep 5
done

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
