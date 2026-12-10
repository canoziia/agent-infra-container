# agent-infra-container

Nix-based **base image** for agent runtime containers.

This repository provides tools, libraries, and a browser-ready fontconfig setup
with Latin, CJK, and color-emoji fonts. It does not start desktop, VNC, MCP, or
application services. Derived runtime images own process
supervision, network exposure, authentication, and lifecycle policy.

The main consumer is
[`darknightlab/pi-web-container`](https://github.com/darknightlab/pi-web-container),
which starts a headless Wayland desktop (`labwc` + `waybar` + `wayvnc`) and its
application services with Supervisor.

## Prebuilt Linux binary support

The image includes [`nix-ld`](https://github.com/nix-community/nix-ld) to run
unpatched, dynamically linked Linux binaries downloaded by third-party tools.
It installs nix-ld at the architecture's standard ELF interpreter path and sets
`NIX_LD` and `NIX_LD_LIBRARY_PATH` in the Docker environment. Compatibility
libraries follow the default library set from the NixOS nix-ld module and are
kept in the runtime profile so image garbage collection preserves them.

This supports native-architecture glibc binaries, not every Linux binary or
cross-architecture execution. Additional application-specific libraries may
still be needed. Nix-packaged interpreters such as Python and Node use their
own store linker, so nix-ld does not automatically fix their native extension
library lookup. Avoid setting `LD_LIBRARY_PATH` globally, as it can interfere
with Nix-packaged programs.

## Interactive shells

The image sets `SHELL` to its runtime Bash and initializes Starship from
`/etc/bashrc`, which Nixpkgs Bash reads for interactive non-login shells.
Login shells initialize it through `/etc/profile`. Pi Web uses `SHELL` to
launch a login shell, and Pixi's interactive Bash subshells load `/etc/bashrc`.
Noninteractive commands do not initialize prompt hooks. No user `.bashrc`
is required, and persistent home directories are not overwritten.

Derived images inherit these shell defaults and the `NIX_LD` variables. After
changing this base image, rebuild derived images with `--pull` after publishing
the updated base, then recreate their containers; restarting an existing
container does not install the changes.

## Included Wayland desktop & computer-use support

The runtime environment includes a lightweight Wayland stack (`labwc`, `waybar`,
`ironbar`, `wayvnc`, `swaybg`, `fuzzel`, `grim`, `wtype`, `wl-clipboard`,
`wlr-randr`, `adw-gtk3`, `labwc-adwaita`, `yaru-theme`, `nautilus`, `gnome-console`,
`pcmanfm`, `novnc`) and
[`computer-use-linux`](https://github.com/agent-sh/computer-use-linux),
allowing a derived image with a running Wayland session to expose native Linux
desktop control over MCP or CLI.

The prebuilt `computer-use-linux` release is packaged by
`nix/computer-use-linux.nix`. The derivation:

- pins the static musl release version and hashes for x86_64 and aarch64 Linux;
- installs both `computer-use-linux` and `computer-use-linux-indicator`;
- provides D-Bus, AT-SPI, `glib.bin` (`gdbus`/`gsettings`), `grim`, and `wtype`
  for semantic accessibility trees, screenshots, and Wayland input.

This base image intentionally does not start `labwc`, `wayvnc`, or
`computer-use-linux mcp`. A derived image should launch them under its own
supervision and agent MCP configuration so they inherit the session's
`XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY`, and `DBUS_SESSION_BUS_ADDRESS`.

## Build

Build the Nix runtime environment:

```bash
cd nix
nix build .#runtimeEnv
```

Build the Docker image from the repository root:

```bash
docker build -t agent-infra-container ./nix
```

Build and inspect `computer-use-linux` independently:

```bash
cd nix
nix build .#computerUseLinux
./result/bin/computer-use-linux --help
```

## Runtime ownership

A derived image is responsible for all of the following:

- starting and supervising the Wayland compositor (`labwc`), bar (`waybar`),
  wallpaper (`swaybg`), and VNC server (`wayvnc` + `novnc`);
- creating any D-Bus/AT-SPI session needed for semantic accessibility tools;
- registering `computer-use-linux mcp` with its agent;
- securing VNC/noVNC or other remote-access endpoints;
- handling health checks, logs, signals, and shutdown.

Do not add service startup commands or network listeners to this base image.
