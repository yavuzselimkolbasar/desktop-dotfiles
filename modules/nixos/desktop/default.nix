# Desktop
{
  config,
  lib,
  pkgs,
  ...
}:

let
  theme = import ../../theme.nix pkgs;
  font = f: "${f.name} ${toString f.size}";
  monitors = config.dotfiles.desktop.monitors;
  loginScreen = import ./login-screen { inherit lib pkgs; };
  wallpaper = file: "file:///run/current-system/sw/share/backgrounds/gnome/${file}";
in
{
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.gnome.core-apps.enable = false;
  services.gnome.gnome-remote-desktop.enable = false;
  services.gnome.sushi.enable = true;

  xdg.mime.defaultApplications = {
    "inode/directory" = "org.gnome.Nautilus.desktop";
    "x-scheme-handler/http" = "brave-origin.desktop";
    "x-scheme-handler/https" = "brave-origin.desktop";
    "text/html" = "brave-origin.desktop";
    "application/xhtml+xml" = "brave-origin.desktop";
  };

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

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  fonts.packages = theme.fonts.packages;
  fonts.fontconfig.defaultFonts = theme.fonts.families;
  environment.systemPackages = [
    theme.icons.package
    theme.cursor.package
  ];

  services.displayManager.gdm.extraPackages = [ loginScreen ];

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

      settings."org/gnome/desktop/background" = {
        picture-uri = wallpaper theme.wallpaper.light;
        picture-uri-dark = wallpaper theme.wallpaper.dark;
        primary-color = theme.wallpaper.color;
      };

      settings."org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = [ loginScreen.extensionUuid ];
      };
    }
  ];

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
