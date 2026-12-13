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
    theming = [ marble-shell-theme ];

    # Steam, Proton-GE and gamescope come from the NixOS gaming module.
    gaming = [
      wineWow64Packages.stable
      winetricks
      steam-rom-manager
    ];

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
    ++ groups.cli
    ++ groups.utilities
    ++ lib.optionals osConfig.dotfiles.features.gaming groups.gaming;
}
