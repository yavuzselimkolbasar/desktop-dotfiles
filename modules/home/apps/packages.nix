# Apps from nixpkgs, grouped by purpose. GNOME extensions live in ../gnome/extensions.nix.
{ lib, osConfig, pkgs, ... }:

let
  groups = with pkgs; {
    gnome = [
      nautilus
      gnome-tweaks
      gnome-software
      evince
      eog
      gnome-disk-utility
      gnome-text-editor
      gnome-console
    ];

    theming = [
      marble-shell-theme
      bibata-cursors
      adw-gtk3
      colloid-icon-theme
    ];

    # Steam, Proton-GE and gamescope come from the NixOS gaming module.
    gaming = [
      wineWow64Packages.stable
      winetricks
      steam-rom-manager
      bottles
    ];

    cli = [
      wget
      git
      fastfetch
    ];

    utilities = [
      obs-studio
      easyeffects
      pavucontrol
      termius
      filezilla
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
