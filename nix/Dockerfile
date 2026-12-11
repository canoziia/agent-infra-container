FROM ghcr.io/nixos/nix:latest

ENV NIX_CONFIG="experimental-features = nix-command flakes" \
    PATH="/nix/var/nix/profiles/runtime/bin:/usr/local/bin:/root/.nix-profile/bin:/usr/bin:/bin" \
    HOME=/root \
    USER=root \
    LOGNAME=root \
    SHELL=/nix/var/nix/profiles/runtime/bin/bash \
    NIX_LD=/nix/var/nix/profiles/runtime/share/nix-ld/lib/ld.so \
    NIX_LD_LIBRARY_PATH=/nix/var/nix/profiles/runtime/share/nix-ld/lib \
    XDG_DATA_DIRS=/nix/var/nix/profiles/runtime/share:/usr/local/share:/usr/share \
    GSK_RENDERER=cairo \
    GIO_EXTRA_MODULES=/nix/var/nix/profiles/runtime/lib/gio/modules \
    TZDIR=/nix/var/nix/profiles/runtime/share/zoneinfo \
    LOCALE_ARCHIVE=/nix/var/nix/profiles/runtime/lib/locale/locale-archive \
    LANG=C.UTF-8

COPY flake.nix flake.lock runtime.nix computer-use-linux.nix /usr/share/agent-infra-container/nix/
COPY patches /usr/share/agent-infra-container/nix/patches
RUN cd /usr/share/agent-infra-container/nix \
 && HOME=/root nix profile add .#runtimeEnv --profile /nix/var/nix/profiles/runtime \
 && setup="$(nix build .#setup --no-link --print-out-paths)" \
 && "$setup/bin/agent-infra-container-setup" \
 && nix-store --gc \
 && rm -rf /root/.cache/nix /root/.local/state/nix

WORKDIR /root
CMD ["/nix/var/nix/profiles/runtime/bin/bash"]
