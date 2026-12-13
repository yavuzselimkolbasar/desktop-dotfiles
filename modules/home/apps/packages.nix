# Apps from nixpkgs, grouped by purpose. Network-facing apps that don't need to
# be native go in flatpak.nix instead, where bubblewrap sandboxes them. GNOME extensions live in ../gnome/extensions.
{ lib, osConfig, pkgs, ... }:

let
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
    # Windows programs run in Bottles (Flatpak), which brings its own Wine.
    gaming = [ steam-rom-manager ];

    # Brave Origin: Brave without Rewards, Wallet, VPN or the Leo AI, free on
    # Linux. Built by nixpkgs from Brave's own signed release.
    browsers = [ brave-origin ];

    cli = [
      wget
      git
      fastfetch
    ];

    utilities = [
      filezilla # built from source by NixOS (the Flathub one isn't from its developers)
      obs-studio
      easyeffects
      pavucontrol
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
}
