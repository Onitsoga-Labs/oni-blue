#!/usr/bin/env bash
# Offline test of the graphics tool (ujust graphics, the installer's check, the login
# notice) and the NVIDIA images' own files, on this computer with no image or VM: fake
# sysfs trees, a small pci.ids, and fake rpm-ostree, mokutil, dms, launch, flatpak,
# pkexec and systemctl. The real ones never run. Needs python3 and jq; the ujust part
# also needs just (skipped without it). Must end with "failed 0". ~5 s.
#   scripts/test-graphics/run.sh
set -u
repo=$(cd "$(dirname "$0")/../.." && pwd)
G=$repo/system_files/usr/libexec/oni-blue/graphics
N=$repo/nvidia/system_files
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# No __pycache__ next to the repo's helpers (system_files goes into the image as it is)
export T LC_ALL=C.UTF-8 XDG_STATE_HOME=$T/state PYTHONDONTWRITEBYTECODE=1
mkdir -p "$T/bin"

# --- Fakes -------------------------------------------------------------------
cat > "$T/pci.ids" <<'F'
# A few lines of /usr/share/hwdata/pci.ids (no RTX 5090: a card newer than the file)
10de  NVIDIA Corporation
	1180  GK104 [GeForce GTX 680]
	1b81  GP104 [GeForce GTX 1070]
	1d81  GV100 [TITAN V]
	2484  GA104 [GeForce RTX 3070]
	28e0  AD107M [GeForce RTX 4060 Max-Q / Mobile]
		1043 1234  A laptop's own name for it
	228b  GA104 High Definition Audio Controller
1002  Advanced Micro Devices, Inc. [AMD/ATI]
	73df  Navi 22 [Radeon RX 6700/6700 XT/6750 XT / 6800M/6850M XT]
8086  Intel Corporation
	4692  Alder Lake-S GT1 [UHD Graphics 730]
	a7a0  Raptor Lake-P [Iris Xe Graphics]
	15f3  Ethernet Controller I225-V
C 03  Display controller
	00  VGA compatible controller
F
# rpm-ostree status prints $T/status.json, or fails without it
cat > "$T/bin/rpm-ostree" <<'F'
#!/bin/sh
echo "$*" >> "$T/rpm-ostree.calls"
[ "$1" != status ] && exit "$(cat "$T/rebase-rc" 2>/dev/null || echo 0)"
[ -f "$T/status.json" ] && exec cat "$T/status.json"
echo "error: This system was not booted via libostree" >&2; exit 1
F
# mokutil: Secure Boot from $T/sb (on, off, else no EFI), the key from $T/enrolled
cat > "$T/bin/mokutil" <<'F'
#!/bin/sh
echo "$*" >> "$T/mokutil.calls"
case "$1" in
  --sb-state) case "$(cat "$T/sb" 2>/dev/null)" in
                on) echo "SecureBoot enabled" ;; off) echo "SecureBoot disabled" ;;
                *) echo "EFI variables are not supported on this system" >&2; exit 1 ;; esac ;;
  --test-key) if [ "$(cat "$T/enrolled" 2>/dev/null)" = yes ]; then echo "$2 is already enrolled"; exit 1; fi
              echo "$2 is not enrolled" ;;
  --import) cat > "$T/mokutil.stdin" ;;
esac
F
# dms notify: logs the call, prints an id and the button in $T/answer
cat > "$T/bin/dms" <<'F'
#!/usr/bin/python3
import json, os, sys
T = os.environ["T"]
with open(f"{T}/dms.calls", "a") as f:
    f.write(json.dumps(sys.argv[1:], ensure_ascii=False) + "\n")
print(7)
print(open(f"{T}/answer").read().strip() if os.path.exists(f"{T}/answer") else "")
F
printf '#!/bin/sh\necho "$*" >> "$T/launch.calls"\n' > "$T/bin/launch"
chmod +x "$T/bin/"*
printf 'fake key\n' > "$T/key.der"
export ONI_GRAPHICS_PCI_IDS=$T/pci.ids ONI_GRAPHICS_OS_RELEASE=$T/os-release ONI_GRAPHICS_KEY=$T/key.der \
       ONI_GRAPHICS_RPM_OSTREE=$T/bin/rpm-ostree ONI_GRAPHICS_MOKUTIL=$T/bin/mokutil

pass=0 fail=0
ok() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }

# A PC: its display controllers (and other devices) as SLOT,CLASS,VENDOR,DEVICE
pc() {
    local root=$T/sys-$1 d slot cls ven id; shift
    rm -rf "$root"; mkdir -p "$root/bus/pci/devices"
    for dev in "$@"; do
        IFS=, read -r slot cls ven id <<<"$dev"
        [[ $slot == *.* ]] || slot=$slot.0
        d="$root/bus/pci/devices/0000:$slot"
        mkdir -p "$d"; echo "0x$cls" > "$d/class"; echo "0x$ven" > "$d/vendor"; echo "0x$id" > "$d/device"
    done
    export ONI_GRAPHICS_SYSFS=$root
}
# The booted image, and the one the next restart boots when it differs
REF=ostree-image-signed:docker://ghcr.io/onitsoga-labs
booted() {
    local nxt=""
    [ -n "${2:-}" ] && nxt="{\"booted\": false, \"container-image-reference\": \"$2\"}, "
    echo "{\"deployments\": [$nxt{\"booted\": true, \"container-image-reference\": \"$1\"}]}" > "$T/status.json"
}
secure() { echo "$1" > "$T/sb"; echo "$2" > "$T/enrolled"; }
j() { "$G" --json | jq -r "$1"; }
plan() { "$G" switch "$1" --dry-run; }
# Run graphics in this process (to swap in the fake launch and pretend to be root);
# PY_LC_ALL sets its language without bash trying a locale this computer may lack
py() {
    env ${PY_LC_ALL:+LC_ALL=$PY_LC_ALL} python3 - "$G" "$repo/system_files/usr/share/oni-blue/i18n" "$@" <<'PY'
import importlib.machinery, importlib.util, os, sys
G, I18N, setup, *args = sys.argv[1:]
sys.path.insert(0, I18N)
import oni_i18n  # noqa: F401 - the repo's translations, not an image's
loader = importlib.machinery.SourceFileLoader("graphics", G)
g = importlib.util.module_from_spec(importlib.util.spec_from_loader("graphics", loader))
loader.exec_module(g)
g.LAUNCH = os.environ["T"] + "/bin/launch"
exec(setup)
sys.exit(g.main(args))
PY
}
notify() { rm -f "$T/dms.calls" "$T/launch.calls"; PATH="$T/bin:$PATH" py "" notify; }
said() { jq -r '.[-2]' "$T/dms.calls" 2>/dev/null; }   # the notification's title
STD=$REF/oni-blue-dx:stable NV=$REF/oni-blue-dx-nvidia:stable

# --- The cards and the variant that fits -------------------------------------
secure off no; booted "$STD"
pc amd 03:00,030000,1002,73df 03:00.1,040300,1002,ab28 02:00,020000,8086,15f3
ok "AMD only: standard" '[ "$("$G" recommend)" = standard ]'
ok "  the card, by name, with the AMD vendor" '[ "$(j ".cards[0] | [.vendor, .name, .family, .pci] | join(\"|\")")" = "amd|AMD Radeon RX 6700/6700 XT/6750 XT / 6800M/6850M XT|standard|0000:03:00.0" ]'
ok "  only display controllers are cards" '[ "$(j ".cards | length")" = 1 ]'
ok "  the image in use, edition, variant, channel" '[ "$(j "[.image, .edition, .variant, .tag] | join(\" \")")" = "oni-blue-dx oni-blue-dx standard stable" ]'
ok "  Secure Boot off" '[ "$(j .secure_boot)" = false ]'
ok "  switching to standard: nothing to do (exit 3)" 'plan standard >/dev/null; [ $? = 3 ]'
ok "  the summary says it fits" '"$G" | grep -qx "This image fits this PC."'

pc intel 00:02,030000,8086,4692
ok "Intel only: standard" '[ "$("$G" recommend)" = standard ] && [ "$(j ".cards[0].name")" = "Intel UHD Graphics 730" ]'

pc rtx3070 01:00,030000,10de,2484 01:00.1,040300,10de,228b
ok "RTX 3070 desktop: nvidia" '[ "$("$G" recommend)" = nvidia ] && [ "$(j ".cards[0].family")" = nvidia ]'
ok "  named from pci.ids" '[ "$(j ".cards[0].name")" = "NVIDIA GeForce RTX 3070" ]'
ok "  the switch: same edition and channel, nvidia" '[ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $NV" ]'
ok "  the summary offers it" '"$G" | grep -q "^Switch: *ujust graphics nvidia$"'
booted "$REF/oni-blue-dx:testing"
ok "  testing stays testing" '[ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $REF/oni-blue-dx-nvidia:testing" ]'
booted "$REF/oni-blue:stable"
ok "  the base edition: oni-blue-nvidia" '[ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $REF/oni-blue-nvidia:stable" ]'
booted "$STD"

pc gtx1070 01:00,030000,10de,1b81
ok "GTX 1070: nvidia-legacy" '[ "$("$G" recommend)" = nvidia-legacy ]'
ok "  the switch: oni-blue-dx-nvidia-legacy" '[ "$(plan nvidia-legacy)" = "$T/bin/rpm-ostree rebase $REF/oni-blue-dx-nvidia-legacy:stable" ]'

pc gtx680 01:00,030000,10de,1180
ok "GTX 680: too old, standard" '[ "$("$G" recommend)" = standard ] && [ "$(j ".cards[0] | .vendor + \" \" + .family")" = "nvidia standard" ]'
ok "  the summary says why" '"$G" | grep -q "too old for NVIDIA"'

pc laptop 00:02,030000,8086,a7a0 01:00,030200,10de,28e0
ok "Intel + RTX 4060 laptop: nvidia" '[ "$("$G" recommend)" = nvidia ]'
ok "  both cards, the 3D controller too" '[ "$(j "[.cards[].vendor] | join(\" \")")" = "intel nvidia" ]'

pc rtx5090 01:00,030000,10de,2b85
ok "RTX 5090, not in pci.ids: nvidia by its device id" '[ "$("$G" recommend)" = nvidia ]'
ok "  named by its ids" '[ "$(j ".cards[0].name")" = "NVIDIA graphics (10de:2b85)" ]'

pc titanv 01:00,030000,10de,1d81
ok "Titan V: nvidia-legacy" '[ "$("$G" recommend)" = nvidia-legacy ]'

pc unknown 01:00,030000,10de,1380 02:00,030000,10de,0fc0
ok "No pci.ids names: Maxwell by id is legacy, Kepler by id too old" 'ONI_GRAPHICS_PCI_IDS=/nonexistent "$G" --json | jq -e "[.cards[].family] == [\"nvidia-legacy\", \"standard\"]" >/dev/null'

# --- The image in use --------------------------------------------------------
pc amd 03:00,030000,1002,73df
booted "$NV"
ok "NVIDIA image, no NVIDIA card: standard fits" '[ "$(j ".recommend + \" \" + .variant")" = "standard nvidia" ]'
ok "  the switch: back to oni-blue-dx" '[ "$(plan standard)" = "$T/bin/rpm-ostree rebase $STD" ]'
ok "  the notice offers the standard image" 'notify; [ "$(said)" = "The standard image fits this PC" ] && grep -q "go=Switch" "$T/dms.calls"'

pc rtx3070 01:00,030000,10de,2484
booted "$STD" "$NV"
ok "A switch waiting for the restart: shown as next" '[ "$(j .next)" = oni-blue-dx-nvidia ] && [ "$(j .variant)" = standard ]'
ok "  switching again: nothing to do (exit 3)" 'out=$(plan nvidia); [ $? = 3 ] && grep -q "already set for the next restart" <<<"$out"'
ok "  no notice" 'notify; [ ! -s "$T/dms.calls" ]'

booted "$REF/../fedora/silverblue@sha256:abc"
ok "Not an ONI BLUE image: no switch (exit 1)" 'plan nvidia 2>/dev/null; [ $? = 1 ]'
ok "  and no notice" 'notify; [ ! -s "$T/dms.calls" ]'
booted "$STD"

rm -f "$T/status.json"
ok "Live USB, no rpm-ostree, no os-release: cards and fit, image null" \
   '"$G" --json | jq -e ".recommend == \"nvidia\" and .image == null and .variant == null and .tag == null" >/dev/null'
ok "  the summary still works" '"$G" | grep -q "no installed ONI BLUE image"'
ok "  no switch (exit 1)" 'plan nvidia 2>/dev/null; [ $? = 1 ]'
printf 'NAME="ONI BLUE DX"\nVARIANT_ID=oni-blue-dx-nvidia-legacy\nIMAGE_ID=oni-blue-dx-nvidia-legacy\n' > "$T/os-release"
ok "rpm-ostree not answering: the image from os-release, no channel" \
   '[ "$(j "[.image, .edition, .variant, (.tag | tostring)] | join(\" \")")" = "oni-blue-dx-nvidia-legacy oni-blue-dx nvidia-legacy null" ]'
rm -f "$T/os-release"; booted "$STD"

ok "Unknown variant: exit 2" 'plan geforce 2>/dev/null; [ $? = 2 ]'
[ "$(id -u)" = 0 ] && echo "Run this as a normal user: the root checks below fail as root."
ok "Switching for real needs root: exit 1" '"$G" switch nvidia 2>/dev/null; [ $? = 1 ] && ! grep -q rebase "$T/rpm-ostree.calls"'
ok "Queuing the key needs root: exit 1" '"$G" enroll 2>/dev/null; [ $? = 1 ]'

# --- Secure Boot -------------------------------------------------------------
secure on no
ok "Secure Boot on, key missing: reported" '[ "$(j "[.secure_boot, .key_enrolled] | map(tostring) | join(\" \")")" = "true false" ]'
ok "  the switch queues the key first, then rebases" \
   '[ "$(plan nvidia)" = "$(printf "%s\n" "$T/bin/mokutil --timeout -1" "$T/bin/mokutil --import $T/key.der" "$T/bin/rpm-ostree rebase $NV")" ]'
ok "  not for the standard image" 'booted "$NV"; pc amd 03:00,030000,1002,73df; ! plan standard | grep -q mokutil'
pc rtx3070 01:00,030000,10de,2484
booted "$NV"
ok "  on the NVIDIA image: the Secure Boot notice" 'notify; [ "$(said)" = "Secure Boot is holding back NVIDIA'"'"'s driver" ] && grep -q "go=Set up" "$T/dms.calls"'
echo go > "$T/answer"
ok "  Set up opens ujust graphics secureboot in a terminal" 'notify; [ "$(cat "$T/launch.calls")" = "--terminal ujust graphics secureboot" ]'
secure on yes
ok "  key enrolled: no notice" 'notify; [ ! -s "$T/dms.calls" ]'
ok "  key enrolled: the switch only rebases" 'booted "$STD"; [ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $NV" ]'
secure on no; rm -f "$T/key.der"
ok "  no key file in this version: the switch still rebases" '[ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $NV" ]'
printf 'fake key\n' > "$T/key.der"
secure none no
ok "No EFI or no mokutil: Secure Boot unknown, no key step" '[ "$(j .secure_boot)" = null ] && [ "$(plan nvidia)" = "$T/bin/rpm-ostree rebase $NV" ]'
ok "  mokutil missing altogether" '[ "$(ONI_GRAPHICS_MOKUTIL=/nonexistent "$G" --json | jq -c "[.secure_boot, .key_enrolled]")" = "[null,null]" ]'

# --- Switching for real (as root, with the fakes) ----------------------------
secure on no; booted "$STD"; rm -f "$T/mokutil.calls" "$T/rpm-ostree.calls" "$T/mokutil.stdin"
ok "Switch as root: exit 0" 'py "g.is_root = lambda: True" switch nvidia >/dev/null'
ok "  MokManager waits (--timeout -1), then the key is queued" 'grep -x -- "--timeout -1" "$T/mokutil.calls" >/dev/null && grep -qx -- "--import $T/key.der" "$T/mokutil.calls"'
ok "  the password, twice, on stdin" '[ "$(cat "$T/mokutil.stdin")" = "$(printf "universalblue\nuniversalblue")" ]'
ok "  then the rebase" 'grep -qx "rebase $NV" "$T/rpm-ostree.calls"'
echo 1 > "$T/rebase-rc"
ok "  a failed rebase: exit 1" 'py "g.is_root = lambda: True" switch nvidia >/dev/null 2>&1; [ $? = 1 ]'
rm -f "$T/rebase-rc" "$T/mokutil.stdin"
ok "Enroll as root: queues the key only" 'py "g.is_root = lambda: True" enroll >/dev/null && [ -s "$T/mokutil.stdin" ]'
secure on yes
ok "  already enrolled: exit 3" 'py "g.is_root = lambda: True" enroll >/dev/null; [ $? = 3 ]'
secure off no

# --- The login notice --------------------------------------------------------
pc rtx3070 01:00,030000,10de,2484
booted "$STD"; rm -f "$T/answer"
ok "RTX 3070 on standard: the NVIDIA notice" 'notify; [ "$(said)" = "Get NVIDIA'"'"'s driver for full speed in games" ]'
ok "  names the card" 'jq -r ".[-1]" "$T/dms.calls" | grep -q "for your NVIDIA GeForce RTX 3070\."'
ok "  Switch, Not now, Don't ask again" 'jq -e "index(\"go=Switch\") and index(\"later=Not now\") and index(\"never=Don'"'"'t ask again\")" "$T/dms.calls" >/dev/null'
ok "  Not now: nothing opens, nothing remembered" 'echo later > "$T/answer"; notify; [ ! -e "$T/launch.calls" ] && [ ! -e "$T/state/oni-blue/graphics.json" ]'
ok "  Switch opens ujust graphics nvidia in a terminal" 'echo go > "$T/answer"; notify; [ "$(cat "$T/launch.calls")" = "--terminal ujust graphics nvidia" ]'
echo never > "$T/answer"; notify
ok "  Don't ask again: remembered for nvidia" 'jq -e ".never == [\"nvidia\"]" "$T/state/oni-blue/graphics.json" >/dev/null'
ok "  and not asked again" 'notify; [ ! -s "$T/dms.calls" ]'
pc gtx1070 01:00,030000,10de,1b81
ok "  another card that fits another image: asked again" 'notify; [ -s "$T/dms.calls" ]'
rm -rf "$T/state" "$T/answer"
pc gtx1070 01:00,030000,10de,1b81; booted "$NV"
ok "GTX 1070 on the nvidia image: offers nvidia-legacy" 'echo go > "$T/answer"; notify; [ "$(cat "$T/launch.calls")" = "--terminal ujust graphics nvidia-legacy" ]'
rm -f "$T/answer"
pc amd 03:00,030000,1002,73df; booted "$STD"
ok "AMD on standard: no notice" 'notify; [ ! -s "$T/dms.calls" ]'
pc rtx3070 01:00,030000,10de,2484
ok "German" 'rm -f "$T/dms.calls"; PATH="$T/bin:$PATH" PY_LC_ALL=de_DE.UTF-8 py "" notify; [ "$(said)" = "Holen Sie sich NVIDIAs Treiber für volle Leistung in Spielen" ] && grep -q "never=Nicht mehr fragen" "$T/dms.calls"'

# --- ujust graphics (the recipe, with fake pkexec and systemctl) --------------
J=$(command -v just || true)
if [ -n "$J" ]; then
    sed "s|^    G=/usr/libexec/oni-blue/graphics$|    G=$G|" "$repo/system_files/usr/share/oni-blue/just/oni-blue.just" > "$T/oni-blue.just"
    printf '#!/bin/sh\necho "$*" >> "$T/pkexec.calls"\nexit "$(cat "$T/pkexec.rc" 2>/dev/null || echo 0)"\n' > "$T/bin/pkexec"
    printf '#!/bin/sh\necho "$*" >> "$T/systemctl.calls"\n' > "$T/bin/systemctl"
    chmod +x "$T/bin/pkexec" "$T/bin/systemctl"
    uj() { rm -f "$T/pkexec.calls" "$T/systemctl.calls"; printf '%s\n' "$1" | PATH="$T/bin:$PATH" "$J" --justfile "$T/oni-blue.just" graphics "${@:2}" 2>&1; }
    pc rtx3070 01:00,030000,10de,2484; booted "$STD"; secure on no
    out=$(uj n nvidia)
    ok "ujust graphics nvidia: the blue screen's steps first" 'grep -q "Choose Enroll MOK, then Continue, then Yes" <<<"$out" && grep -q "universalblue" <<<"$out"'
    ok "  one admin prompt: pkexec graphics switch nvidia" '[ "$(cat "$T/pkexec.calls")" = "$G switch nvidia" ]'
    ok "  then asks to restart; no means no" '[ ! -e "$T/systemctl.calls" ]'
    out=$(uj y nvidia)
    ok "  yes restarts" '[ "$(cat "$T/systemctl.calls")" = reboot ]'
    echo 126 > "$T/pkexec.rc"; out=$(uj y nvidia); rc=$?; rm -f "$T/pkexec.rc"
    ok "  no password: nothing changed, no restart" '[ $rc != 0 ] && grep -q "Nothing changed (no password given)." <<<"$out" && [ ! -e "$T/systemctl.calls" ]'
    secure off no
    ok "  Secure Boot off: no steps" '! uj n nvidia | grep -q "Enroll MOK"'
    out=$(uj n "")
    ok "ujust graphics: the summary, then offers the switch; no keeps it" 'grep -q "Fits it best:  nvidia" <<<"$out" && grep -qx "Nothing changed." <<<"$out" && [ ! -e "$T/pkexec.calls" ]'
    out=$(uj y "")
    ok "  yes switches to nvidia" '[ "$(cat "$T/pkexec.calls")" = "$G switch nvidia" ]'
    out=$(uj n standard)
    ok "ujust graphics standard on that PC: already, no prompt" 'grep -q "already uses oni-blue-dx" <<<"$out" && [ ! -e "$T/pkexec.calls" ]'
    out=$(uj n nvidia-legacy)
    ok "ujust graphics nvidia-legacy for an RTX card: asks first" 'grep -q "fit nvidia better" <<<"$out" && grep -q "Nothing changed." <<<"$out" && [ ! -e "$T/pkexec.calls" ]'
    pc amd 03:00,030000,1002,73df
    out=$(uj n "")
    ok "ujust graphics on a PC it fits: no question" '! grep -q "Nothing changed." <<<"$out" && grep -q "This image fits this PC." <<<"$out"'
    out=$(uj n secureboot)
    ok "ujust graphics secureboot, Secure Boot off: nothing to do" 'grep -q "Secure Boot is off" <<<"$out" && [ ! -e "$T/pkexec.calls" ]'
    secure on no; booted "$NV"
    out=$(uj n secureboot)
    ok "ujust graphics secureboot: steps, then pkexec graphics enroll" 'grep -q "Enroll MOK" <<<"$out" && [ "$(cat "$T/pkexec.calls")" = "$G enroll" ]'
    out=$(uj n geforce); rc=$?
    ok "ujust graphics geforce: how to use it" '[ $rc != 0 ] && grep -q "Use: ujust graphics" <<<"$out"'
    secure off no
else
    echo "SKIP ujust graphics (no just here)"
fi

# --- NVIDIA images: session environment (uwsm) -------------------------------
# The snippet with /sys pointed at a fake tree; prints what it exports
envs() { sed "s|/sys/|$T/env-sys/|g" "$N/etc/xdg/uwsm/env-hyprland.d/nvidia" > "$T/env.sh"
         env -i PATH="$PATH" ${1:+LIBVA_DRIVER_NAME=$1} sh -c '. "$1"; echo "${LIBVA_DRIVER_NAME:-}|${NVD_BACKEND:-}|${__oni_other-unset}"' sh "$T/env.sh"; }
fake_sys() { rm -rf "$T/env-sys"; pc env "$@"; mv "$T/sys-env" "$T/env-sys"; mkdir -p "$T/env-sys/module/nvidia"; echo 580.95.05 > "$T/env-sys/module/nvidia/version"; }
ok "uwsm env passes sh -n" 'sh -n "$N/etc/xdg/uwsm/env-hyprland.d/nvidia"'
fake_sys 01:00,030000,10de,2484 02:00,020000,8086,15f3
ok "  NVIDIA only: VA-API on the card, helpers unset" '[ "$(envs)" = "nvidia|direct|unset" ]'
ok "  yours wins" '[ "$(envs vdpau)" = "vdpau|direct|unset" ]'
fake_sys 00:02,030000,8086,a7a0 01:00,030200,10de,28e0
ok "  Intel + NVIDIA laptop: nothing set" '[ "$(envs)" = "||unset" ]'
fake_sys 01:00,030000,10de,2484 0a:00,030000,1002,164e
ok "  AMD + NVIDIA: nothing set" '[ "$(envs)" = "||unset" ]'
fake_sys 01:00,030000,10de,2484; rm -rf "$T/env-sys/module"
ok "  NVIDIA's driver not loaded: nothing set" '[ "$(envs)" = "||unset" ]'

# --- NVIDIA images: Flatpak's part for the driver ----------------------------
# flatpak: remotes from $T/fp-remotes, runtimes from $T/fp-runtimes, installed refs in
# $T/fp-installed; each install is logged and becomes installed
cat > "$T/bin/flatpak" <<'F'
#!/bin/sh
case "$1" in
  remotes) cat "$T/fp-remotes" 2>/dev/null ;;
  list) cat "$T/fp-runtimes" 2>/dev/null ;;
  info) grep -qxF "$3" "$T/fp-installed" 2>/dev/null ;;
  install) echo "$*" >> "$T/fp.calls"; for a; do :; done; echo "$a" >> "$T/fp-installed" ;;
esac
F
chmod +x "$T/bin/flatpak"
mkdir -p "$T/fp-sys"; echo 580.95.05 > "$T/fp-sys/version"
sed "s|/sys/module/nvidia/version|$T/fp-sys/version|" "$N/usr/libexec/oni-blue/nvidia-flatpak-sync" > "$T/fp-sync"
sync_() { rm -f "$T/fp.calls"; PATH="$T/bin:$PATH" bash "$T/fp-sync" >/dev/null; }
echo flathub > "$T/fp-remotes"; : > "$T/fp-runtimes"; : > "$T/fp-installed"
ok "Flatpak sync: no runtimes, nothing to get" 'sync_; [ ! -e "$T/fp.calls" ]'
echo org.freedesktop.Platform/x86_64/24.08 > "$T/fp-runtimes"
ok "  runtimes: GL and GL32 for driver 580-95-05, from flathub" 'sync_; [ "$(cat "$T/fp.calls")" = "$(printf "%s\n" "install --system --noninteractive -y flathub org.freedesktop.Platform.GL.nvidia-580-95-05//1.4" "install --system --noninteractive -y flathub org.freedesktop.Platform.GL32.nvidia-580-95-05//1.4")" ]'
ok "  both there: nothing to get" 'sync_; [ ! -e "$T/fp.calls" ]'
echo 590.48.01 > "$T/fp-sys/version"
ok "  a new driver: its parts" 'sync_; [ "$(grep -c "nvidia-590-48-01//1.4" "$T/fp.calls")" = 2 ]'
: > "$T/fp-remotes"; echo 600.1 > "$T/fp-sys/version"
ok "  no flathub remote: nothing" 'sync_; [ ! -e "$T/fp.calls" ]'

echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
