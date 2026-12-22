# Oni Blue DX: the image CI publishes (.github/workflows/build.yml) and scripts/build.sh builds.
# Fedora Silverblue (GNOME, x86 + ARM) + Hyprland + Dux Modular Shell (DMS).
ARG FEDORA_VERSION=45

# Build scripts live in scratch stages so they never land in the final image. Each step
# sees only the scripts it runs: a step reruns when its own files change, never because
# another script did (docs/MAINTAINING.md -> Fast rebuilds).
FROM scratch AS ctx
COPY build_files /
FROM scratch AS hyprbars-ctx
COPY build_files/build-hyprbars.sh build_files/build-hyprgrass.sh build_files/hyprland-pins.sh /
FROM scratch AS icons-ctx
COPY build_files/render-icons.sh build_files/render-plymouth.py build_files/render-grub-theme.py /
FROM scratch AS xembed-ctx
COPY build_files/build-xembedsniproxy.sh /
FROM scratch AS packages-ctx
COPY build_files/build-packages.sh build_files/packages.txt build_files/hyprland-pins.sh /

# Throwaway stage: compile the hyprbars title-bar plugin and hyprgrass (touchscreen
# gestures); no Fedora package has either. The three throwaway stages build at the same
# time (podman build --jobs=0), each with its own dnf cache so two installs never share one.
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS hyprbars
RUN --mount=type=bind,from=hyprbars-ctx,source=/,target=/ctx \
    --mount=type=cache,id=dnf-hyprbars,dst=/var/cache/libdnf5 \
    /ctx/build-hyprbars.sh && /ctx/build-hyprgrass.sh

# Throwaway stage: KDE's xembedsniproxy, so old X11 apps' tray icons show in DMS's tray
# (Fedora has it only inside all of plasma-workspace)
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS xembedsniproxy
RUN --mount=type=bind,from=xembed-ctx,source=/,target=/ctx \
    --mount=type=cache,id=dnf-xembed,dst=/var/cache/libdnf5 \
    /ctx/build-xembedsniproxy.sh

# Throwaway stage: render the Oni Blue logo into every place Fedora puts its own,
# the boot splash pieces and the boot menu theme. (The welcome guide is hand-built static files in
# system_files/usr/share/oni-blue/guide/; docs/GUIDE.md is its text version.)
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS icons
COPY branding/logo /logo
COPY branding/avatars /avatars
COPY branding/wordmark/oni-blue-wordmark-dx-text-on-dark.svg /wordmark.svg
COPY branding/wordmark/oni-blue-wordmark-dx-text-centered-on-dark.svg /wordmark-centered.svg
RUN --mount=type=bind,from=icons-ctx,source=/,target=/ctx \
    --mount=type=cache,id=dnf-icons,dst=/var/cache/libdnf5 \
    /ctx/render-icons.sh /logo /out && \
    dnf5 -y install python3 grub2-tools-extra rsms-inter-fonts jetbrains-mono-fonts >/dev/null && \
    python3 /ctx/render-plymouth.py /logo/oni-blue-mark-on-dark.svg /out/usr/share/plymouth/themes/oni-blue /wordmark.svg && \
    python3 /ctx/render-grub-theme.py /logo/oni-blue-mark-on-dark.svg /wordmark-centered.svg /usr/share/fonts/rsms-inter-fonts /out/usr/share/oni-blue/grub

FROM quay.io/fedora-ostree-desktops/silverblue:${FEDORA_VERSION}

# Homebrew (Universal Blue): unpacks on first boot, updates itself, no restart needed
# Pinned by digest: it writes root files into the OS (Renovate updates the pin)
COPY --from=ghcr.io/ublue-os/brew:latest@sha256:5f432f48d8638406765feffbbb2f2f1e20c22a3e9e6d718605f40e67af18545c /system_files /

# Packages and pinned downloads first, in their own layer: an edit to system_files or
# build.sh reuses it. The only system files the install needs: the login screen's fixed
# user numbers and our greetd config (so the greeter's install script leaves it alone).
COPY system_files/etc/sysusers.d/ /etc/sysusers.d/
COPY system_files/etc/greetd/config.toml /etc/greetd/config.toml
RUN --mount=type=bind,from=packages-ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build-packages.sh

COPY system_files/ /
# AI tools other people submitted (community/README.md): data the AI Tools app lists
COPY community/tools/ /usr/share/oni-blue/ai-tools-app/community/
COPY --from=icons /out/ /
COPY --from=hyprbars /out/libhyprbars.so /usr/lib64/hyprland/plugins/libhyprbars.so
COPY --from=hyprbars /out/hyprland-version /usr/lib64/hyprland/plugins/hyprbars.built-for
COPY --from=hyprbars /out/LICENSE /usr/share/licenses/hyprbars/LICENSE
COPY --from=hyprbars /out/libhyprgrass.so /usr/lib64/hyprland/plugins/libhyprgrass.so
COPY --from=hyprbars /out/hyprgrass-licenses/ /usr/share/licenses/hyprgrass/
COPY --from=xembedsniproxy /out/xembedsniproxy /usr/bin/xembedsniproxy
COPY --from=xembedsniproxy /out/licenses/ /usr/share/licenses/xembedsniproxy/

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

# The build number (45.YYYYMMDD.N, the same as the image's version label that
# rpm-ostree shows) in /usr/lib/os-release, for fastfetch and anything else that asks.
# PRETTY_NAME becomes "ONI BLUE DX 45.YYYYMMDD.N": DMS's Software updates shows that
# name, and so do the boot menu entries, so an older version is easy to spot. Without
# "(Fedora 45)" an entry fits the boot menu PCs already have (it's never rewritten).
# The oni.build boot option keeps those entries right. ostree rewrites them only when
# the kernel, initramfs or boot options change, and our initramfs is the same on most
# nights, so the menu would keep showing the old number. The kernel ignores the option.
# Last and on its own: it changes every build, so nothing above reruns for it.
ARG IMAGE_VERSION=
RUN if [ -n "$IMAGE_VERSION" ]; then \
      sed -i -e "s/^VERSION=.*/VERSION=\"$IMAGE_VERSION\"/" \
             -e "s/^PRETTY_NAME=\"\(.*\) (Fedora [0-9]*)\"$/PRETTY_NAME=\"\1 $IMAGE_VERSION\"/" /usr/lib/os-release && \
      printf 'IMAGE_ID=oni-blue-dx\nIMAGE_VERSION=%s\nOSTREE_VERSION=%s\n' "$IMAGE_VERSION" "$IMAGE_VERSION" >> /usr/lib/os-release && \
      printf 'kargs = ["oni.build=%s"]\n' "$IMAGE_VERSION" > /usr/lib/bootc/kargs.d/90-oni-build.toml && \
      grep -qx "IMAGE_VERSION=$IMAGE_VERSION" /usr/lib/os-release && \
      grep -qx "PRETTY_NAME=\"ONI BLUE DX $IMAGE_VERSION\"" /usr/lib/os-release && \
      grep -q "\"oni.build=$IMAGE_VERSION\"" /usr/lib/bootc/kargs.d/90-oni-build.toml; fi

RUN bootc container lint
