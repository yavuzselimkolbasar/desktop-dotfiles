# GNOME appearance
{ lib, pkgs, ... }:

let
  theme = import ../../theme.nix pkgs;
  wallpaper = name: "file:///run/current-system/sw/share/backgrounds/gnome/${name}";
  font = f: "${f.name} ${toString f.size}";

  background = {
    picture-options = "zoom";
    color-shading-type = "solid";
    primary-color = theme.wallpaper.color;
    secondary-color = "#000000";
  };
in
{
  gtk = {
    enable = true;
    inherit (theme) colorScheme;
    theme = theme.gtk;
    iconTheme = { inherit (theme.icons) name package; };
    font = theme.fonts.ui;
    gtk4.theme = null;
  };

  home.pointerCursor = {
    inherit (theme.cursor) name package size;
    gtk.enable = true;
    x11.enable = true;
    dotIcons.enable = true;
  };

  home.sessionVariables.XCURSOR_SIZE = lib.mkForce "";

  qt = {
    enable = true;
    platformTheme.name = "gtk3";
    style.name = "adwaita-dark";
  };
  home.packages = [
    pkgs.qadwaitadecorations-qt6
    theme.sounds.package
  ];
  home.sessionVariables.QT_WAYLAND_DECORATION = "adwaita";
  systemd.user.sessionVariables.QT_WAYLAND_DECORATION = "adwaita";

  home.file =
    lib.genAttrs (map (folder: ".icons/${folder}") theme.icons.folders) (path: {
      source = "${theme.icons.package}/share/icons/${lib.removePrefix ".icons/" path}";
    })
    // {
      ".themes/${theme.gtk.name}".source = "${theme.gtk.package}/share/themes/${theme.gtk.name}";
    };
  xdg.dataFile."fonts/desktop".source = "${
    pkgs.symlinkJoin {
      name = "desktop-fonts";
      paths = theme.fonts.packages;
    }
  }/share/fonts";

  dconf.settings = {
    "org/gnome/desktop/interface" = {
      accent-color = theme.accent;
      document-font-name = font theme.fonts.document;
      monospace-font-name = font theme.fonts.mono;
      clock-format = "12h";
      clock-show-weekday = true;
      enable-animations = true;
      enable-hot-corners = false;
      gtk-enable-primary-paste = false;
    };

    "org/gnome/shell/extensions/user-theme".name = theme.shellTheme;

    "org/gnome/desktop/sound" = {
      theme-name = theme.sounds.name;
      event-sounds = true;
    };

    "org/gnome/desktop/background" = background // {
      picture-uri = wallpaper theme.wallpaper.light;
      picture-uri-dark = wallpaper theme.wallpaper.dark;
    };

    "org/gnome/desktop/screensaver" = background // {
      picture-uri = wallpaper theme.wallpaper.dark;
    };
  };
}
