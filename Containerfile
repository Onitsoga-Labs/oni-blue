# Oni Blue: Universal Blue custom image, Hyprland + DankMaterialShell
ARG BASE_IMAGE=ghcr.io/ublue-os/base-main
ARG FEDORA_VERSION=43

# Build scripts live in a scratch stage so they never land in the final image
FROM scratch AS ctx
COPY build_files /

FROM ${BASE_IMAGE}:${FEDORA_VERSION}

COPY system_files/ /

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

RUN bootc container lint
