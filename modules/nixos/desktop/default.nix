{ pkgs, ... }:

{
  # GNOME on Wayland, with GDM.
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.gnome.core-apps.enable = false; # apps are chosen in modules/home/apps
  services.gnome.gnome-remote-desktop.enable = false; # one less listening service

  environment.gnome.excludePackages = with pkgs; [
    gnome-tour
    gnome-user-docs
    yelp
  ];

  services.flatpak.enable = true;

  environment.sessionVariables.NIXOS_OZONE_WL = "1"; # Electron/Chromium on Wayland

  fonts.packages = with pkgs; [
    inter
    noto-fonts
    noto-fonts-color-emoji
  ];
}
