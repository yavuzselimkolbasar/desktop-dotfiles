# Native apps
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  spotify = pkgs.symlinkJoin {
    name = "spotify";
    paths = [ pkgs.spotify ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/spotify \
        --unset NIXOS_OZONE_WL \
        --add-flags --ozone-platform=x11
    '';
  };

  vaktisalah = pkgs.callPackage ./vaktisalah { };

  # spotifast (FHS for Soloist)
  spotifast = pkgs.buildFHSEnv {
    name = "spotifast";
    targetPkgs =
      p: [
        p.spotifast
        p.libpulseaudio
        p.gcc.cc.lib
        p.ffmpeg_7-headless
      ];
    runScript = "spotifast";
    extraInstallCommands = ''
      mkdir -p $out/share
      ln -s ${pkgs.spotifast}/share/applications $out/share/applications
      ln -s ${pkgs.spotifast}/share/icons $out/share/icons
    '';
  };
  vaktisalahDesktop = "io.github.eminfedar.vaktisalah-gtk-rs";

  groups = with pkgs; {
    gnome = [
      nautilus
      gnome-tweaks
      gnome-software
      papers
      loupe
      gnome-disk-utility
      gnome-text-editor
      ptyxis
    ];

    theming = [ (marble-shell-theme.override { colors = [ "blue" ]; }) ];

    gaming = [
      steam-rom-manager
      umu-launcher
      vulkan-tools
    ];

    browsers = [ brave-origin ];

    cli = [
      wget
      git
      fastfetch
      wl-clipboard
    ];

    utilities = [
      filezilla
      obs-studio
      easyeffects
      spotify
      spotifast
      pavucontrol
      vaktisalah
    ];
  };
in
{
  home.packages =
    groups.gnome
    ++ groups.theming
    ++ groups.browsers
    ++ groups.cli
    ++ groups.utilities
    ++ lib.optionals osConfig.dotfiles.features.gaming groups.gaming;

  home.sessionVariables = lib.mkIf osConfig.dotfiles.features.gaming {
    PROTONPATH = "${pkgs.proton-ge-bin.steamcompattool}";
  };

  xdg.autostart = {
    enable = true;
    entries = [
      "${
        pkgs.makeDesktopItem {
          name = "vaktisalah-tray";
          desktopName = "Vakt-i Salah (tray)";
          icon = vaktisalahDesktop;
          exec = "${lib.getExe vaktisalah} --hidden";
          noDisplay = true;
        }
      }/share/applications/vaktisalah-tray.desktop"
    ];
  };

  home.activation.vaktisalahSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    old="$HOME/.var/app/${vaktisalahDesktop}/config/${vaktisalahDesktop}/preferences.json"
    new="${config.xdg.configHome}/${vaktisalahDesktop}/preferences.json"
    if [ -f "$old" ] && [ ! -e "$new" ]; then
      run mkdir -p "$(dirname "$new")"
      run cp "$old" "$new"
    fi
  '';
}
