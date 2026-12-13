{ lib, pkgs, ... }:

let
  theme = import ../../theme.nix pkgs;
  font = f: "${f.name} ${toString f.size}";
in
{
  # GNOME on Wayland, with GDM.
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.gnome.core-apps.enable = false; # apps are chosen in modules/home/apps
  services.gnome.gnome-remote-desktop.enable = false; # one less listening service
  services.gnome.sushi.enable = true; # Space previews a file in Files

  # Folders open in Files, not in VSCodium (which also says it opens them);
  # links and web pages in Brave Origin. A default you pick yourself in
  # Settings still wins.
  xdg.mime.defaultApplications = {
    "inode/directory" = "org.gnome.Nautilus.desktop";
    "x-scheme-handler/http" = "brave-origin.desktop";
    "x-scheme-handler/https" = "brave-origin.desktop";
    "text/html" = "brave-origin.desktop";
    "application/xhtml+xml" = "brave-origin.desktop";
  };

  environment.gnome.excludePackages = with pkgs; [
    gnome-tour
    gnome-user-docs
    yelp
  ];

  services.flatpak.enable = true;

  environment.sessionVariables.NIXOS_OZONE_WL = "1"; # Electron/Chromium on Wayland

  # Fonts, icons and cursor of the design (../../theme.nix), system-wide so the
  # login screen and apps that don't ask GNOME use them too.
  fonts.packages = theme.fonts.packages;
  fonts.fontconfig.defaultFonts = theme.fonts.families;
  environment.systemPackages = [
    theme.icons.package
    theme.cursor.package
  ];

  # The login screen looks like the desktop: dark, same accent, cursor,
  # icons and font.
  programs.dconf.profiles.gdm.databases = [
    {
      settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-${theme.colorScheme}";
        accent-color = theme.accent;
        icon-theme = theme.icons.name;
        cursor-theme = theme.cursor.name;
        cursor-size = lib.gvariant.mkInt32 theme.cursor.size;
        font-name = font theme.fonts.ui;
        monospace-font-name = font theme.fonts.mono;
      };
    }
  ];
}
