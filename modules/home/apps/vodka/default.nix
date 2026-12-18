# VODKA sandbox
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  cfg = osConfig.dotfiles.vodka;
  home = "/home/${osConfig.dotfiles.user.name}";
  enabled = osConfig.dotfiles.features.gaming && cfg.gameDir != null;
  nvidia = osConfig.dotfiles.hardware.gpu == "nvidia";

  version = "0.7.7";

  mods = import ./mods.nix { inherit lib pkgs; };
  net = import ./net.nix { inherit pkgs; };
  resolv = pkgs.writeText "vodka-resolv.conf" "nameserver 10.64.0.1\n";

  vpn-up = pkgs.writeShellApplication {
    name = "vodka-vpn-up";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      iproute2
      jq
      libnotify
      wireguard-tools
    ];
    text = builtins.readFile ./vpn-up.sh;
  };

  vpn-setup = pkgs.writeShellApplication {
    name = "vodka-vpn-setup";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      gnused
      jq
      osConfig.services.mullvad-vpn.package
      wireguard-tools
    ];
    runtimeEnv.DATA_DIR = cfg.dataDir;
    text = builtins.readFile ./vpn-setup.sh;
  };

  release = pkgs.fetchurl {
    url = "https://github.com/skuza-oss/vodka/releases/download/v${version}/vodka-linux-x86_64.tar.gz";
    sha256 = "b1f7d2a418094d909a6667dba03966fdd00ecd4346929645201b8852c22fdd4e";
  };

  sdkCabinet = pkgs.fetchurl {
    url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
    sha256 = "d951f1eefc051643ed28a0ba8bee804097bb9d6e7ee309d5c1be04f8272c0486";
  };
  compilerMember = "fil3585cb2ea5db13cc0838f8d06b5c9679";
  compilerSha256 = "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914";

  vodka =
    pkgs.runCommand "vodka-${version}"
      {
        nativeBuildInputs = [ pkgs.cabextract ];
        meta.license = lib.licenses.unfree;
      }
      ''
        tar -xzf ${release}
        cabextract -q -L -F ${compilerMember} -d sdk ${sdkCabinet}
        echo "${compilerSha256}  sdk/${compilerMember}" | sha256sum -c --quiet -
        mv vodka $out
        install -m 444 sdk/${compilerMember} $out/d3dcompiler_47.dll
        # The launcher opens this lock before checking its folder; it can't
        # create it in the read-only store, so it's made here (empty).
        : > $out/.vodka-install.lock
      '';

  launcherRuntime = pkgs.buildFHSEnv {
    name = "vodka-launcher-runtime";
    targetPkgs =
      p:
      (with p; [
        gtk3
        webkitgtk_4_1
        libsoup_3
        glib
        cairo
        gdk-pixbuf
        dbus
        bash
        coreutils
        gnugrep
        gnused
        findutils
        curl
        cabextract
        xdg-utils
        umu-launcher
      ])
      ++ lib.optional nvidia osConfig.hardware.nvidia.package.bin;
    runScript = "bash";
  };

  settings = pkgs.writeText "vodka-settings.env" (
    lib.concatStrings (lib.mapAttrsToList (name: value: "${name}=${value}\n") cfg.settings)
  );

  shortcuts = pkgs.writers.writePython3 "vodka-shortcuts" {
    libraries = [ pkgs.python3Packages.vdf ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./shortcuts.py);

  vodka-sandbox = pkgs.writeShellApplication {
    name = "vodka-sandbox";
    runtimeInputs = with pkgs; [
      bubblewrap
      gamemode
      coreutils
      util-linux
      findutils
      gnugrep
      libnotify
    ];
    runtimeEnv = {
      VODKA = vodka;
      LAUNCHER_RUNTIME = launcherRuntime;
      SETTINGS = settings;
      SHORTCUTS = shortcuts;
      UMU = pkgs.umu-launcher;
      PROTON_GE = pkgs.proton-ge-bin.steamcompattool;
      GAME_DIR = cfg.gameDir;
      DATA_DIR = cfg.dataDir;
      GAME_NAME = cfg.name;
      NET = cfg.network;
    }
    // lib.optionalAttrs cfg.mods { MODS = mods.runner; }
    // lib.optionalAttrs (cfg.network == "mullvad") {
      PASTA = "${net}/bin/pasta";
      VPN_UP = lib.getExe vpn-up;
      RESOLV = resolv;
    };
    text = builtins.readFile ./vodka-sandbox.sh;
  };
in
lib.mkIf enabled {
  home.packages = [ vodka-sandbox ] ++ lib.optional (cfg.network == "mullvad") vpn-setup;

  home.file."${cfg.dataDir}/vodka-sandbox".source = lib.getExe vodka-sandbox;

  xdg.desktopEntries.vodka-launcher = {
    name = "VODKA";
    comment = "${cfg.name}: settings and Play, in the sandbox";
    icon = "applications-games";
    exec = "vodka-sandbox --launcher";
    categories = [ "Game" ];
  };

  # Discord Rich Presence helper
  xdg.configFile."gta6-discord-rpc/config.json" = lib.mkIf cfg.mods {
    text = builtins.toJSON {
      check_updates = false;
      paths = {
        vise_json = "${home}/${cfg.dataDir}/runner/scripts/.data/discord_rpc.json";
        larp_data_dir = "${home}/${cfg.dataDir}/home/.local/share/vodka/data";
      };
    };
  };
  systemd.user.services.gta6-discord-rpc = lib.mkIf cfg.mods {
    Unit.Description = "GTA VI Discord Rich Presence";
    Service = {
      ExecStartPre = pkgs.writeShellScript "gta6-discord-rpc-config" ''
        ${pkgs.jq}/bin/jq --arg s "$XDG_RUNTIME_DIR/.flatpak/dev.vencord.Vesktop/xdg-run/discord-ipc-0" \
          '.paths.ipc_socket = $s' ${home}/.config/gta6-discord-rpc/config.json > "$XDG_RUNTIME_DIR/gta6-discord-rpc.json"
      '';
      ExecStart = "${pkgs.python3}/bin/python3 -I ${mods.rpc}/gta6_rpc.py --config-file %t/gta6-discord-rpc.json";
      Restart = "on-failure";
      RestartSec = 10;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
