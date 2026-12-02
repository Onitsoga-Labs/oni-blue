# Oni Blue DX: VM test prototype.
# Fedora Silverblue (GNOME, x86 + ARM) + Hyprland + Dux Modular Shell (DMS).
# The real build moves to BlueBuild with the Bluefin layers; this is for VM testing.
ARG FEDORA_VERSION=45

# Build scripts live in a scratch stage so they never land in the final image
FROM scratch AS ctx
COPY build_files /

# Throwaway stage: compile the hyprbars title-bar plugin (no Fedora package exists)
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS hyprbars
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    /ctx/build-hyprbars.sh

# Throwaway stage: render the Oni Blue logo into every place Fedora puts its own,
# the boot splash pieces and the boot menu theme. (The welcome guide is hand-built static files in
# system_files/usr/share/oni-blue/guide/; docs/GUIDE.md is its text version.)
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS icons
COPY branding/logo /logo
COPY branding/avatars /avatars
COPY branding/wordmark/oni-blue-wordmark-dx-text-on-dark.svg /wordmark.svg
COPY branding/wordmark/oni-blue-wordmark-dx-text-centered-on-dark.svg /wordmark-centered.svg
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    /ctx/render-icons.sh /logo /out && \
    dnf5 -y install python3 grub2-tools-extra rsms-inter-fonts jetbrains-mono-fonts >/dev/null && \
    python3 /ctx/render-plymouth.py /logo/oni-blue-mark-on-dark.svg /out/usr/share/plymouth/themes/oni-blue /wordmark.svg && \
    python3 /ctx/render-grub-theme.py /logo/oni-blue-mark-on-dark.svg /wordmark-centered.svg /usr/share/fonts/rsms-inter-fonts /out/usr/share/oni-blue/grub

FROM quay.io/fedora-ostree-desktops/silverblue:${FEDORA_VERSION}

# Homebrew (Universal Blue): unpacks on first boot, updates itself, no restart needed
# Pinned by digest: it writes root files into the OS (Renovate updates the pin)
COPY --from=ghcr.io/ublue-os/brew:latest@sha256:5f432f48d8638406765feffbbb2f2f1e20c22a3e9e6d718605f40e67af18545c /system_files /
COPY system_files/ /
COPY --from=icons /out/ /
COPY --from=hyprbars /out/libhyprbars.so /usr/lib64/hyprland/plugins/libhyprbars.so
COPY --from=hyprbars /out/hyprland-version /usr/lib64/hyprland/plugins/hyprbars.built-for
COPY --from=hyprbars /out/LICENSE /usr/share/licenses/hyprbars/LICENSE

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

RUN bootc container lint
