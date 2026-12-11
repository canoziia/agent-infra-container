{ pkgs, lib }:
# cua-driver (https://github.com/trycua/cua) — cross-platform computer-use
# automation driver. There is no nixpkgs package, so this wraps the official
# prebuilt release: the binaries are dynamically linked against libxkbcommon,
# libX11 and libXi, which autoPatchelfHook points at the Nix store.
#
# Wayland support is opt-in at runtime with CUA_DRIVER_RS_ENABLE_WAYLAND=1; a
# wlroots compositor then needs its IPC socket (SWAYSOCK, or
# HYPRLAND_INSTANCE_SIGNATURE) so the driver can verify which window it drives.
let
  version = "0.73.7";

  arch =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      "x86_64"
    else if pkgs.stdenv.hostPlatform.isAarch64 then
      "arm64"
    else
      throw "cua-driver: unsupported platform ${pkgs.stdenv.hostPlatform.system}";

  sha256 =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      "dd1fe766084961b7b13117b87321d7fc501ace870eb2d50330ef94921ba1081e"
    else if pkgs.stdenv.hostPlatform.isAarch64 then
      "78fb9aa5808d9957a5d2fa1f6d65bd490ca1a724806760a71d38c51afd26d680"
    else
      throw "cua-driver: no hash for ${arch}";
in
pkgs.stdenv.mkDerivation {
  pname = "cua-driver";
  inherit version;

  src = pkgs.fetchurl {
    url = "https://github.com/trycua/cua/releases/download/cua-driver-rs-v${version}/cua-driver-rs-${version}-linux-${arch}-binary.tar.gz";
    inherit sha256;
  };

  nativeBuildInputs = [ pkgs.autoPatchelfHook ];
  buildInputs = with pkgs; [
    libxkbcommon
    libx11
    libxi
    stdenv.cc.cc.lib
  ];

  dontBuild = true;
  dontStrip = true;

  # The release tarball holds several files next to one directory
  # (wayland-helper/), and stdenv's source-root heuristic then cd's into that
  # directory. Extract it without the heuristic so every file stays reachable.
  unpackPhase = ''
    runHook preUnpack
    tar xzf "$src"
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    install -d "$out/bin" "$out/share/cua-driver"
    install -m755 cua-driver "$out/bin/cua-driver"
    install -m755 cua-cursor-theme "$out/bin/cua-cursor-theme"

    # The SDK library, the Node runtime and the ABI header are resolved next to
    # the binary at runtime, so keep them together under share/cua-driver.
    install -m755 libcua_driver_sdk.so "$out/share/cua-driver/"
    install -m755 cua_driver_node_runtime.node "$out/share/cua-driver/"
    install -m644 cua_driver_abi.h "$out/share/cua-driver/"
    cp -r wayland-helper "$out/share/cua-driver/"

    runHook postInstall
  '';

  meta = with lib; {
    description = "Cross-platform computer-use automation driver (cua) with a Wayland backend";
    homepage = "https://github.com/trycua/cua";
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    mainProgram = "cua-driver";
  };
}
