---
name: oni-installer-iso
description: Build, test or change Oni Blue's live installer ISO and its wizard. Use when scripts/make-iso.sh fails, when changing installer/ (wizard, backend, live boot), or when asked to try the install in a VM or write it to a USB drive.
---

# Oni Blue installer ISO

**First, check this still applies.** bootc-image-builder, osbuild and bootc change often.
Check `scripts/make-iso.sh`, `installer/` and `docs/MAINTAINING.md` → Installer ISO
before following a step, and fix them together when one is wrong.

## Pieces

- `installer/Containerfile` + `installer/build.sh`: the OS image plus live boot
  (dracut dmsquash-live), tty1 auto-login for `liveuser` (greetd off; see MAINTAINING.md for why), our wizard, first-boot jobs masked.
- Wizard: `installer/files/usr/share/oni-blue/installer/shell.qml` (Quickshell).
  Your style (page 13): light or dark and Windows/Mac/GNOME; `finish` seeds DMS's
  `isLightMode` and the Presets marker (MAINTAINING → Your style).
  Screens: Welcome, Disk, Account, Wallpapers, Internet (optional), Privacy, Install. Plain, friendly words on every screen.
  Backend (root): `installer/files/usr/libexec/oni-blue/oni-install`
  (`disks`, `start DISK [--encrypt [--tpm]]`, `finish < account.json`, `wifi < wifi.json`,
  `autoinstall`). The copy starts while the person types their account.
- Unattended test install (tests only): `VM_AUTOINSTALL=scripts/autoinstall.example.json
  scripts/run-vm.sh`. Answers go in through QEMU fw_cfg `opt/oni-blue/autoinstall`
  (only a VM has it); the wizard clicks through by itself and the installed system gets
  the serial login and logs in by itself, like `make-disk.sh` disks. Details: `docs/MAINTAINING.md` → Installer ISO. Offline test:
  `scripts/test-autoinstall/run.sh`.
- Wizard animation: `OniMark.qml` uses the boot splash pieces in
  `/usr/share/plymouth/themes/oni-blue/` (Boot, Progress, Spin-up finish, Needs attention).
- Languages (ONI-165): every word the wizard shows goes through `i18n.tr("...")`, with
  `translations/<lang>.json` next to `shell.qml` (23 languages; `python3
  scripts/check-translations.py` must say OK). The welcome screen's language button
  switches it; a pick other than English goes to `account.json` as `lang` and `finish`
  seeds DMS's `locale` once. Right to left mirrors. Backend lines stay English: the
  wizard translates them in `root.said()`. Details: MAINTAINING → Translations → The
  installer wizard.
- Backend output protocol: `STEP`, `DETAIL`, `PROGRESS`, `ERROR` lines. Failures name the
  failed command; logs in `/run/oni-install/install.log` and `bootc.log`.
- Look at the wizard fast, without an ISO: see `docs/MAINTAINING.md` → Installer ISO
  (offscreen `qs` with a `FloatingWindow` copy and `grabToImage`).
- Boot menu look: `installer/theme-iso.sh` patches the finished ISO (the GRUB config in
  the appended EFI partition too); `make-iso.sh` runs it. Installed systems get
  `/boot/grub2/oni-blue` and an "Oni Blue" firmware entry from `boot_setup` in the
  backend. See `docs/MAINTAINING.md` → Boot menu (GRUB).
- Test the boot menu with Secure Boot on too (Fedora's `OVMF_CODE.secboot.fd`): GRUB
  then refuses fonts, so anything that must look right is a picture.
- Live session: `/etc/profile.d/oni-live.sh` starts Hyprland on tty1, retries, then
  prints help. Never `uwsm check may-start` (it said no on a laptop).
- `scripts/make-iso.sh`: builds the installer image, then runs
  `image-builder build generic-iso` in a throwaway bcvk VM (needs real root). Each image
  goes into the VM's storage in one `skopeo copy` (store spec with
  `overlay.imagestore=` on the read-only host storage), not through an OCI folder.
  `--anaconda` builds Fedora's Anaconda ISO instead.

## Known traps

- Stick boot speed: GRUB reads the whole live initramfs before anything shows. Keep it
  small (`installer/build.sh` omits graphics drivers and network; the build fails past
  160 MB). GRUB's text window is all that shows then: `starting.cfg` echoes "Starting
  the installer". Fedora's signed GRUB has no `background_image`/`background_color`;
  any failing command there stops boot at "Press any key". Test with `VM_ISO_MBPS=5`.
- `/boot/efi` must be labeled (`chcon ... boot_t`) before the ESP is mounted on it.
- Done screen: `oni-install unplug-watch` restarts once the stick is out (watcher runs
  from RAM, bash builtins only).
- Builder work folder must be on the scratch disk (`/var/cache/image-builder/store`
  volume); overlay-on-overlay breaks copying the OS image into the ISO.
- The installer image is image-builder's toolbox: it needs squashfs-tools, xorriso,
  isomd5sum (installed in `installer/build.sh`).
- Anaconda mode needs `--force-repo` (builder only knows Fedora's OS names).
- The ISO carries the OS as `ghcr.io/onitsoga-labs/oni-blue-dx:stable`.
- dracut's "installing '/root' to '/root'" message is harmless.
- `setfiles -r` needs real paths: in the live session `/mnt` links to `/var/mnt`, and
  with the link it labels nothing ("Not a directory", exit 255). Use `realpath` and
  log its output; never send it to /dev/null (2026-11-29).
- bootc leaves the target read-only (remount rw before writing); find the deployment as
  `ostree/deploy/*/deploy/*.N`; bind /proc /sys /dev with `--rbind` + `--make-rslave`.
- Driving the VM: `output/vmkeys.sh` (QEMU sendkey) and `output/vmtype.sh "text"`; the
  wizard works fully by keyboard. In the live session, Ctrl+Alt+F3 gives a text console
  (user `liveuser`, no password); mount the shared folder with
  `sudo mount -t 9p oniout /run/s` to pass scripts in and logs out.
- One build or VM at a time. Build the OS image first (`scripts/build.sh`).

## Test

0. Offline first: `scripts/test-autoinstall/run.sh`. For a fresh install with no
   typing: `VM_NOGL=1 VM_AUTOINSTALL=scripts/autoinstall.example.json scripts/run-vm.sh`,
   then `scripts/vm-exec.sh` and `scripts/vm-checks/run.sh` on the installed system.
   Steps 1-2 stay for testing the screens themselves.
1. Delete `output/iso/target.qcow2`, then `VM_NOGL=1 scripts/run-vm.sh --iso`.
2. Go through every screen with screenshots (QEMU screendump works with `VM_NOGL=1`).
   The VM has a cable (user networking); `VM_NONET=1`
   checks the offline path (the Internet screen is skipped).
3. Time the copy (`/run/oni-install/copy-seconds`).
4. Reboot into the disk: LUKS prompt, login, the account exists, no GNOME setup.
Writing a USB stick erases it: confirm the exact drive with the owner first.
