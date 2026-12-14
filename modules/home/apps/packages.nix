# Apps from nixpkgs, grouped by purpose. Network-facing apps that don't need to
# be native go in flatpak.nix instead, where bubblewrap sandboxes them. GNOME extensions live in ../gnome/extensions.
{ config, lib, osConfig, pkgs, ... }:

let
  # The official Spotify app. It runs as an X11 app on purpose: on Wayland it
  # has to draw its own window frame, and its Chromium has no GTK, so that
  # frame is a plain blue one. Under X11 GNOME draws its normal title bar.
  # NIXOS_OZONE_WL would make its launcher drop X11, so it is unset here.
  # Native rather than Flatpak: the Flatpak defaults to Wayland and gets the
  # same blue frame. Its network rule is 008-spotify in the app firewall.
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

  # Prayer times (./vaktisalah): native and patched so it waits in the tray and
  # warns with a notification only. Started at login below.
  vaktisalah = pkgs.callPackage ./vaktisalah { };
  vaktisalahDesktop = "io.github.eminfedar.vaktisalah-gtk-rs";

  groups = with pkgs; {
    gnome = [
      nautilus
      gnome-tweaks
      gnome-software
      papers # documents and PDFs
      loupe # images
      gnome-disk-utility
      gnome-text-editor
      ptyxis # terminal with tabs and Distrobox containers
    ];

    # The GTK theme, icons and cursor come with the design (../gnome/appearance.nix).
    # Only the blue variant the design uses, not all 20 colours.
    theming = [ (marble-shell-theme.override { colors = [ "blue" ]; }) ];

    # Steam, Proton-GE and gamescope come from the NixOS gaming module; other
    # Windows programs run in Bottles (Flatpak), which brings its own Wine, or
    # with umu-launcher (`umu-run game.exe`): Proton outside Steam, the way
    # Steam runs it (Steam Linux Runtime, protonfixes).
    gaming = [
      steam-rom-manager
      umu-launcher
      vulkan-tools # vulkaninfo: check the game sees the NVIDIA GPU, not llvmpipe
    ];

    # Brave Origin: Brave without Rewards, Wallet, VPN or the Leo AI, free on
    # Linux. Built by nixpkgs from Brave's own signed release.
    browsers = [ brave-origin ];

    cli = [
      wget
      git
      fastfetch
      wl-clipboard # wl-copy / wl-paste: lets terminal apps (Claude Code) paste images
    ];

    utilities = [
      filezilla # built from source by NixOS (the Flathub one isn't from its developers)
      obs-studio
      easyeffects
      spotify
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

  # umu-run uses the system's Proton-GE (the same one Steam has) instead of
  # downloading its own. Another one: PROTONPATH=GE-Proton umu-run ... (latest)
  # or PROTONPATH=~/.local/share/Steam/compatibilitytools.d/<name>.
  home.sessionVariables = lib.mkIf osConfig.dotfiles.features.gaming {
    PROTONPATH = "${pkgs.proton-ge-bin.steamcompattool}";
  };

  # Vakt-i Salah starts at login in the tray only (--hidden), no window.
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

  # The Flathub version kept its settings (place, warning minutes) inside its
  # sandbox folder. Copy them once to where the native app looks, so nothing
  # has to be set up again.
  home.activation.vaktisalahSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    old="$HOME/.var/app/${vaktisalahDesktop}/config/${vaktisalahDesktop}/preferences.json"
    new="${config.xdg.configHome}/${vaktisalahDesktop}/preferences.json"
    if [ -f "$old" ] && [ ! -e "$new" ]; then
      run mkdir -p "$(dirname "$new")"
      run cp "$old" "$new"
    fi
  '';
}
