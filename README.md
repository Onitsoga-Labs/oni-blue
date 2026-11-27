# Oni Blue

Custom Universal Blue (bootc) image: Fedora atomic base + Hyprland + DankMaterialShell.

## Layout
- `Containerfile` – image definition (base: `ghcr.io/ublue-os/base-main`)
- `build_files/build.sh`, `packages.txt` – COPRs and packages
- `system_files/` – files copied verbatim into the image (`/etc/skel` defaults etc.)
- `.github/workflows/build.yml` – builds and pushes to GHCR daily and on push

## Local build (needs podman)
    podman build -t oni-blue:dev .

## Install
From any bootc/Universal Blue system, once the image is on GHCR:

    sudo bootc switch ghcr.io/Onitsoga-Labs/oni-blue:latest

## TODO / unverified
- Confirm COPR package names (`dms`, `hyprland`) resolve on Fedora 43; adjust `packages.txt`.
- Display manager: greetd is installed but not yet configured (consider `dms-greeter`).
- Image signing (cosign), ISO build via bootc-image-builder (`disk_config/`).

## Test in a VM
Requires podman (rootful), QEMU/KVM, Nix (for OVMF firmware).

    scripts/build.sh      # build image
    scripts/make-disk.sh  # bootc-image-builder -> output/qcow2/disk.qcow2
    scripts/run-vm.sh     # boot it (login oni / oni)
