# VODKA (github.com/skuza-oss/vodka) runs an Xbox Series title from your own
# game files through Proton. Here it runs only inside a bubblewrap sandbox
# (vodka-sandbox.sh): no network, none of your files, read-only program and
# game folders, and a private home of its own for the Proton prefix and saves.
# On when dotfiles.vodka.gameDir is set.
#
# Nothing of the game is in this repository: VODKA and Microsoft's shader
# compiler are downloaded at a pinned version and checked against the
# checksums below, and the optional runtimes (DLSS, FSR, XeSS, SDL3...) are
# your own files, imported with `vodka-sandbox --import-runtimes DIR` and
# checked against the checksums the VODKA launcher itself expects.
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  cfg = osConfig.dotfiles.vodka;
  enabled = osConfig.dotfiles.features.gaming && cfg.gameDir != null;
  nvidia = osConfig.dotfiles.hardware.gpu == "nvidia";

  version = "0.7.2";

  # The Linux package of the release (the launchers, vodka.exe and the scripts).
  release = pkgs.fetchurl {
    url = "https://github.com/skuza-oss/vodka/releases/download/v${version}/vodka-linux-x86_64.tar.gz";
    sha256 = "c56a3d70600d195f42e664536082d6cefac3900d4c818eae5a51639eeb2b1b46";
  };

  # Microsoft's x64 d3dcompiler_47.dll from the Windows SDK, the same file and
  # checksums VODKA's own `linux/setup.sh --install-compiler` uses. Without it
  # some shaders fail (missing `Load4`). Microsoft Windows SDK license.
  sdkCabinet = pkgs.fetchurl {
    url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
    sha256 = "d951f1eefc051643ed28a0ba8bee804097bb9d6e7ee309d5c1be04f8272c0486";
  };
  compilerMember = "fil3585cb2ea5db13cc0838f8d06b5c9679";
  compilerSha256 = "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914";

  # VODKA as one read-only folder. Built with runCommand, so nothing is
  # stripped or patched: the files stay exactly as released.
  vodka =
    pkgs.runCommand "vodka-${version}"
      {
        nativeBuildInputs = [ pkgs.cabextract ];
        meta.license = lib.licenses.unfree; # the SDK's shader compiler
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

  # The prebuilt desktop launcher expects a normal Linux /usr/lib. It gets one
  # in this container, and the container itself runs only inside the sandbox.
  launcherRuntime = pkgs.buildFHSEnv {
    name = "vodka-launcher-runtime";
    targetPkgs =
      p:
      (with p; [
        # libraries the launcher links against
        gtk3
        webkitgtk_4_1
        libsoup_3
        glib
        cairo
        gdk-pixbuf
        dbus
        # tools VODKA's linux/setup.sh and linux/run.sh call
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
      # /usr/bin/nvidia-smi: where the launcher reads the GPU, its memory and the
      # driver version from. The system's own driver package.
      ++ lib.optional nvidia osConfig.hardware.nvidia.package.bin;
    runScript = "bash";
  };

  settings = pkgs.writeText "vodka-settings.env" (
    lib.concatStrings (lib.mapAttrsToList (name: value: "${name}=${value}\n") cfg.settings)
  );

  # Adds the game to Steam (non-Steam shortcuts) and Cartridges.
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
      util-linux # flock
      findutils
      gnugrep
    ];
    runtimeEnv = {
      VODKA = vodka;
      LAUNCHER_RUNTIME = launcherRuntime;
      SETTINGS = settings;
      SHORTCUTS = shortcuts;
      UMU = pkgs.umu-launcher;
      # Used when no GE-Proton is installed in Steam (compatibilitytools.d).
      PROTON_GE = pkgs.proton-ge-bin.steamcompattool;
      GAME_DIR = cfg.gameDir;
      DATA_DIR = cfg.dataDir;
      GAME_NAME = cfg.name;
    };
    text = builtins.readFile ./vodka-sandbox.sh;
  };
in
lib.mkIf enabled {
  home.packages = [ vodka-sandbox ];

  # A fixed path for Steam's shortcuts (Steam runs them with its own PATH).
  home.file."${cfg.dataDir}/vodka-sandbox".source = lib.getExe vodka-sandbox;

  # The VODKA launcher (settings, saves, logs, Play), in the sandbox as well.
  xdg.desktopEntries.vodka-launcher = {
    name = "VODKA";
    comment = "${cfg.name}: settings and Play, in the sandbox";
    icon = "applications-games";
    exec = "vodka-sandbox --launcher";
    categories = [ "Game" ];
  };
}
