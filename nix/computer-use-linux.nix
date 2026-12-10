{ pkgs, lib }:
# computer-use-linux (https://github.com/agent-sh/computer-use-linux) — native
# Linux desktop control for AI agents across Wayland (labwc/wlroots, GNOME,
# KDE, Hyprland, Sway, niri, COSMIC) and X11.
#
# Uses the official static musl prebuilt binaries from GitHub Releases so no
# ELF interpreter or RPATH patching is needed inside the container.
let
  version = "0.7.68";

  target =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      "x86_64-unknown-linux-musl"
    else if pkgs.stdenv.hostPlatform.isAarch64 then
      "aarch64-unknown-linux-musl"
    else
      throw "computer-use-linux: unsupported platform ${pkgs.stdenv.hostPlatform.system}";

  mainHash =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      "cbc01d50d1b819fd06997fb27028ee51f07173112757461f92dc602a8c6b534f"
    else if pkgs.stdenv.hostPlatform.isAarch64 then
      "bd1054587537b9ae773e03ae08ec6f935bf767e8db598a218e0838ddc969feb9"
    else
      throw "computer-use-linux: no hash for ${target}";

  indicatorHash =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      "d39b97ee7dcaaecf8937a014d52b0fe5d749d7333044de1920190a941857e9b4"
    else if pkgs.stdenv.hostPlatform.isAarch64 then
      "a5203de528158130831eae92295ec6aee7b2cad1e88021ee54725a73c67a3b8e"
    else
      throw "computer-use-linux-indicator: no hash for ${target}";

  mainBin = pkgs.fetchurl {
    url = "https://github.com/agent-sh/computer-use-linux/releases/download/v${version}/computer-use-linux-${target}";
    sha256 = mainHash;
  };

  indicatorBin = pkgs.fetchurl {
    url = "https://github.com/agent-sh/computer-use-linux/releases/download/v${version}/computer-use-linux-indicator-${target}";
    sha256 = indicatorHash;
  };

  licenseFile = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/agent-sh/computer-use-linux/v${version}/LICENSE";
    sha256 = "099sl3d358586vdpalvhdcvq7c634q5pjznzz6xw4a7j9nc6flw6";
  };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "computer-use-linux";
  inherit version;

  dontUnpack = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    install -Dm755 ${mainBin} $out/bin/computer-use-linux
    install -Dm755 ${indicatorBin} $out/bin/computer-use-linux-indicator
    install -Dm644 ${licenseFile} $out/share/licenses/computer-use-linux/LICENSE
  '';

  meta = with lib; {
    description = "Native Linux desktop control for AI agents over MCP and CLI (prebuilt static binary)";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
  };
}
