{
  pkgs,
  inputs,
  system,
}:

let
  nixIndex = inputs.nix-index-database.packages.${system}.nix-index-with-db;

  computerUseLinux = pkgs.callPackage ./computer-use-linux.nix { };

  # glibc locale data. glibcLocalesUtf8 only carries en_US.UTF-8, so a Chinese
  # session could not even call setlocale() and stayed English whatever LANG
  # said. Ship zh_CN.UTF-8 too: the image still defaults to C.UTF-8 (English),
  # and a container may opt into Chinese with LANG=zh_CN.UTF-8 in compose.yaml.
  localeArchive = pkgs.glibcLocales.override {
    allLocales = false;
    locales = [
      "C.UTF-8/UTF-8"
      "en_US.UTF-8/UTF-8"
      "zh_CN.UTF-8/UTF-8"
    ];
  };

  # Allow GNOME Files (Nautilus) to run in this uid-0 development container
  # without breaking D-Bus / AT-SPI authentication.
  nautilusRoot = pkgs.nautilus.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/nautilus-main.c \
        --replace-fail 'if (getuid () == 0)' 'if (0)'
    '';
  });

  labwcAdwaita =
    let
      src = pkgs.fetchFromGitHub {
        owner = "davidphilipbarr";
        repo = "labwc-adwaita";
        rev = "8f5418965026e0b82da937cb32f174c5c0878633";
        sha256 = "0bk6iq0943ym64n36ykn7niql38znwaixvv41kznxm7mn249a1mn";
      };
    in
    pkgs.runCommand "labwc-adwaita" { } ''
      mkdir -p "$out/share/themes"
      cp -r "${src}/themes/." "$out/share/themes/"
    '';

  # Match the default libraries in nixpkgs' NixOS nix-ld module.
  nixLdLibraries = pkgs.buildEnv {
    name = "agent-infra-container-nix-ld-libraries";
    pathsToLink = [ "/lib" ];
    extraPrefix = "/share/nix-ld";
    ignoreCollisions = true;
    paths = map pkgs.lib.getLib (
      with pkgs;
      [
        zlib
        zstd
        stdenv.cc.cc
        curl
        openssl
        attr
        libssh
        bzip2
        libxml2
        acl
        libsodium
        util-linux
        xz
        systemd
      ]
    );
    postBuild = ''
      ln -s ${pkgs.stdenv.cc.bintools.dynamicLinker} $out/share/nix-ld/lib/ld.so
    '';
  };

  fontPackages = with pkgs; [
    dejavu_fonts
    liberation_ttf
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];

  fontConfig = pkgs.makeFontsConf {
    fontDirectories = fontPackages;
    includes = [ "${pkgs.fontconfig.out}/etc/fonts/conf.d" ];
  };

  fontEnv = pkgs.buildEnv {
    name = "agent-infra-container-fonts";
    paths = fontPackages;
    pathsToLink = [ "/share/fonts" ];
  };

  # Compile a single merged GSettings schema directory under XDG_DATA_DIRS so
  # Chromium's GTK3 file chooser (upload/save dialogs) and PCManFM work without
  # per-package GSETTINGS_SCHEMA_DIR wrappers.
  glibSchemas =
    pkgs.runCommand "agent-infra-container-glib-schemas"
      {
        nativeBuildInputs = [ pkgs.glib.dev ];
      }
      ''
        mkdir -p "$out/share/glib-2.0/schemas"
        for dir in \
          "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas" \
          "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}/glib-2.0/schemas" \
          "${pkgs.gtk4}/share/gsettings-schemas/${pkgs.gtk4.name}/glib-2.0/schemas" \
          "${nautilusRoot}/share/gsettings-schemas/${nautilusRoot.name}/glib-2.0/schemas" \
          "${pkgs.gnome-console}/share/gsettings-schemas/${pkgs.gnome-console.name}/glib-2.0/schemas"; do
          if [ -d "$dir" ]; then
            cp -n "$dir"/*.xml "$out/share/glib-2.0/schemas/" 2>/dev/null || true
          fi
        done
        glib-compile-schemas "$out/share/glib-2.0/schemas"
      '';

  starshipConfig = (pkgs.formats.toml { }).generate "starship.toml" {
    add_newline = true;
    character = {
      success_symbol = "[\\$](bold green) ";
      error_symbol = "[\\$](bold red) ";
    };
  };

  bashrc = pkgs.writeText "bashrc" ''
    export STARSHIP_CONFIG=/etc/starship.toml
    eval "$(starship init bash)"
    source ${nixIndex}/etc/profile.d/command-not-found.sh
  '';

  profile = pkgs.writeText "profile" ''
    case $- in *i*) . /etc/bashrc ;; esac
  '';

  loginDefs = pkgs.writeText "login.defs" ''
    ENV_PATH PATH=/nix/var/nix/profiles/runtime/bin:/usr/local/bin:/root/.nix-profile/bin:/usr/bin:/bin
    ENV_SUPATH PATH=/nix/var/nix/profiles/runtime/bin:/usr/local/bin:/root/.nix-profile/bin:/usr/bin:/bin
    ALWAYS_SET_PATH yes
  '';

  pam = pkgs.writeText "pam-container" ''
    auth sufficient pam_rootok.so
    account required pam_permit.so
    session required pam_permit.so
  '';

  sudoers = pkgs.writeText "sudoers" ''
    Defaults secure_path="/nix/var/nix/profiles/runtime/bin:/usr/local/bin:/root/.nix-profile/bin:/usr/bin:/bin"
    root ALL=(ALL:ALL) ALL
  '';

  setup = pkgs.writeShellScriptBin "agent-infra-container-setup" ''
    set -eu

    install -Dm644 ${profile} /etc/profile
    install -Dm644 ${bashrc} /etc/bashrc
    install -Dm644 ${loginDefs} /etc/login.defs
    install -Dm644 ${fontConfig} /etc/fonts/fonts.conf
    install -Dm644 ${starshipConfig} /etc/starship.toml
    install -Dm644 ${pam} /etc/pam.d/su
    install -Dm644 ${pam} /etc/pam.d/sudo
    install -Dm440 ${sudoers} /etc/sudoers

    rm /bin/sh /usr/bin/env
    rmdir /bin /usr/bin
    ln -s /nix/var/nix/profiles/runtime/bin /usr/bin
    ln -s /nix/var/nix/profiles/runtime/bin /usr/sbin
    ln -s usr/bin /bin
    ln -s usr/sbin /sbin

    ldpath="$(< ${pkgs.nix-ld}/nix-support/ldpath)"
    mkdir -p "$(dirname "$ldpath")"
    ln -s ${pkgs.nix-ld}/libexec/nix-ld "$ldpath"

    mkdir -p /usr/share
    ln -sfn /nix/var/nix/profiles/runtime/share/zoneinfo /usr/share/zoneinfo

    mkdir -p -m 700 /root
  '';
in
{
  runtimeEnv = pkgs.buildEnv {
    name = "agent-infra-container-runtime";
    pathsToLink = [
      "/bin"
      # Desktop entries, icons, MIME database, and compiled GSettings schemas
      # discovered via XDG_DATA_DIRS by Chromium's GTK file chooser, PCManFM, and xdg-open.
      "/share/applications"
      # D-Bus uses XDG_DATA_DIRS to discover the AT-SPI bus and registry.
      "/share/dbus-1"
      # Fontconfig scans this stable profile path rather than per-package store paths.
      "/share/fonts"
      "/share/glib-2.0/schemas"
      "/share/icons"
      "/share/mime"
      # Keep the linker and compatibility libraries rooted through the runtime profile.
      "/share/nix-ld"
      "/share/themes"
      "/share/zoneinfo"
      # glibc locale archive: LANG/LC_ALL from the environment only take effect
      # when the locale exists in the archive pointed to by LOCALE_ARCHIVE.
      "/lib/locale"
      # GIO settings backends. libdconfsettings.so implements the dconf GSettings
      # backend, which is the one GTK 4 reads; without it GTK 4 apps fall back to
      # the compiled-in defaults (Adwaita) whatever gsettings says.
      "/lib/gio/modules"
    ];
    ignoreCollisions = true;
    paths = with pkgs; [
      actionlint
      adw-gtk3
      adwaita-icon-theme
      at-spi2-core
      bashInteractive
      bc
      chromium
      cloudflared
      cmake
      computerUseLinux
      coreutils
      curl
      dbus
      dconf
      dconf.lib
      diffutils
      direnv
      dnsutils
      ethtool
      file
      fontconfig
      fontEnv
      fuzzel
      gawk
      gcc
      gdu
      gh
      git
      git-lfs
      glib.bin
      glibSchemas
      glibc.bin
      glibc.getent
      gnumake
      gnupg
      gnused
      gnome-console
      go
      grim
      gsettings-desktop-schemas
      gtk3
      hicolor-icon-theme
      inetutils
      inputs.nix-index-database.packages.${system}.nix-index-with-db
      iperf3
      ipmitool
      iproute2
      ironbar
      jq
      labwc
      labwcAdwaita
      lbzip2
      lean4
      localeArchive
      lsof
      nautilusRoot
      net-tools
      nexttrace
      nixd
      nixfmt
      nix-ld
      nixLdLibraries
      nodejs_latest
      novnc
      openssl
      patch
      pcmanfm
      perl
      pixi
      pkg-config
      poppler-utils
      procps
      psmisc
      python3Packages.supervisor
      reptyr
      ripgrep
      rsync
      shadow.su
      shared-mime-info
      shellcheck
      sqlite
      sshpass
      starship
      sudo
      swaybg
      tcpdump
      texliveFull
      tmux
      tzdata.out
      unzip
      util-linux
      vim
      waybar
      wayvnc
      wget
      which
      wl-clipboard
      wlr-randr
      wtype
      xdg-utils
      yaru-theme
      ydotool
      yq-go
      zip
    ];
  };

  inherit setup computerUseLinux;
}
