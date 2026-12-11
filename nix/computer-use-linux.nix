{ pkgs, lib }:
# computer-use-linux (https://github.com/agent-sh/computer-use-linux) — native
# Linux desktop control for AI agents across Wayland (labwc/wlroots, GNOME,
# KDE, Hyprland, Sway, niri, COSMIC) and X11.
#
# Built from source instead of using the upstream static musl binaries, because
# the container needs `patches/wlr-virtual-pointer.patch`: it teaches the
# absolute pointer to inject through zwlr_virtual_pointer_manager_v1 when
# /dev/uinput is missing, or when the compositor never reads uinput devices
# (a headless wlroots session, WLR_BACKENDS=headless, keeps no libinput seat).
# Without it, coordinate clicks, drags and wheel scrolls have no route at all
# inside the container, while AT-SPI element actions keep working.
#
# The patch is local to this repository. When bumping `version`, rebase it onto
# the new tag and refresh both hashes: `nix build` prints the expected value on
# the first failure.
let
  version = "0.7.68";
in
pkgs.rustPlatform.buildRustPackage {
  pname = "computer-use-linux";
  inherit version;

  src = pkgs.fetchFromGitHub {
    owner = "agent-sh";
    repo = "computer-use-linux";
    rev = "v${version}";
    hash = "sha256-5jc1IKmGtpB+fTjuqKekRTtx1vAn7QjLw0hsokRsR3k=";
  };

  cargoHash = "sha256-L2A2ht0MidRCuadFJpOZwcZ6Hd/YennhkJE/Aao4rfw=";

  patches = [ ./patches/wlr-virtual-pointer.patch ];

  cargoBuildFlags = [
    "--bin"
    "computer-use-linux"
    "--bin"
    "computer-use-linux-indicator"
  ];

  # Only the tests that cover the patched module, the pointer it plugs into,
  # and its diagnostics wiring run here; the rest of the suite drives a live
  # desktop session. libtest matches these against the full test path, so
  # "wlr_pointer" covers every test in `src/wlr_pointer.rs`.
  cargoTestFlags = [
    "--lib"
    "--"
    "wlr_pointer"
    "abs_pointer"
    "wlr_virtual_pointer"
  ];

  postInstall = ''
    install -Dm644 LICENSE $out/share/licenses/computer-use-linux/LICENSE
  '';

  meta = with lib; {
    description = "Native Linux desktop control for AI agents over MCP and CLI (with a wlroots virtual-pointer backend)";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "computer-use-linux";
  };
}
