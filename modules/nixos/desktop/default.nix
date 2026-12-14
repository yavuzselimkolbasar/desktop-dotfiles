{ config, lib, pkgs, ... }:

let
  theme = import ../../theme.nix pkgs;
  font = f: "${f.name} ${toString f.size}";
  monitors = config.dotfiles.desktop.monitors;
  loginScreen = import ./login-screen { inherit lib pkgs; };
  wallpaper = file: "file:///run/current-system/sw/share/backgrounds/gnome/${file}";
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

  # Brave: middle-click autoscroll, like on Windows (click the wheel, move the
  # mouse to scroll, click again to stop). Chromium has it on Linux but off by
  # default. An overlay, so every rule that names Brave's exact path (firewall,
  # Falco) points at this same build.
  nixpkgs.overlays = [
    (_final: prev: {
      brave-origin = prev.brave-origin.override {
        commandLineArgs = "--enable-blink-features=MiddleClickAutoscroll";
      };
    })
  ];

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

  # GDM finds our login-screen extension here (its data folders).
  services.displayManager.gdm.extraPackages = [ loginScreen ];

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

      # Same wallpaper as the desktop, drawn by our login-screen extension.
      settings."org/gnome/desktop/background" = {
        picture-uri = wallpaper theme.wallpaper.light;
        picture-uri-dark = wallpaper theme.wallpaper.dark;
        primary-color = theme.wallpaper.color;
      };

      # Our login-screen extension (./login-screen): straight to the password
      # box, wallpaper behind it.
      settings."org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = [ loginScreen.extensionUuid ];
      };
    }
  ];

  # The login screen uses the desktop's monitor layout (dotfiles.desktop.monitors),
  # so it appears on the primary monitor instead of one it picks itself. Mutter
  # reads a system-wide monitors.xml from /etc/xdg; the greeter's own config
  # folders get a link too. GDM runs its greeters as gdm-greeter, -2, ... -5.
  environment.etc."xdg/monitors.xml" = lib.mkIf (monitors != null) { source = monitors; };
  systemd.tmpfiles.rules = lib.mkIf (monitors != null) (
    lib.concatMap
      (
        name:
        let
          home = "/run/gdm/home/${name}";
        in
        [
          "d ${home} 0700 ${name} gdm"
          "d ${home}/.config 0711 ${name} gdm"
          "L+ ${home}/.config/monitors.xml - - - - ${monitors}"
        ]
      )
      [
        "gdm-greeter"
        "gdm-greeter-2"
        "gdm-greeter-3"
        "gdm-greeter-4"
        "gdm-greeter-5"
      ]
  );
}
