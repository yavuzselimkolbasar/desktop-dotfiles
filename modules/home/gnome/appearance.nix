# Applies the design in ../../theme.nix to the session: GNOME Shell, GTK 2/3/4,
# Qt, the cursor and fonts, and makes the same theme, icons, cursor and fonts
# visible inside Flatpak sandboxes (see ../apps/flatpak.nix).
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
  # GTK settings files and the matching GNOME keys (theme, icons, font,
  # dark style), so GTK apps outside GNOME's control look the same.
  gtk = {
    enable = true;
    inherit (theme) colorScheme;
    theme = theme.gtk;
    iconTheme = { inherit (theme.icons) name package; };
    font = theme.fonts.ui;
    gtk4.theme = null; # libadwaita apps use the accent colour, not a theme
  };

  # One cursor everywhere: GTK, Qt, XWayland apps and Flatpaks.
  home.pointerCursor = {
    inherit (theme.cursor) name package size;
    gtk.enable = true;
    x11.enable = true;
    dotIcons.enable = true;
  };

  # Home Manager exports XCURSOR_SIZE (24) for every app. X11 apps (Steam,
  # Spotify, ...) prefer it over the size GNOME gives them (Xcursor.size), and
  # with fractional scaling GNOME runs them at 2x and shrinks them again: the
  # cursor becomes a dot. Left empty, libXcursor falls back to GNOME's value.
  # Wayland apps don't need it: GTK reads GNOME's setting, Qt defaults to 24.
  home.sessionVariables.XCURSOR_SIZE = lib.mkForce "";

  # Qt apps (OpenSnitch prompts, qBittorrent, ...) follow GTK's fonts and dark
  # style and draw Adwaita title bars instead of their own.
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

  # Flatpak apps can't see the system's themes. They do look in ~/.icons,
  # ~/.themes and ~/.local/share/fonts, which the Flatpak settings let them
  # read, so the same ones are linked there.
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

    # The lock screen shows the same picture as the desktop.
    "org/gnome/desktop/screensaver" = background // {
      picture-uri = wallpaper theme.wallpaper.dark;
    };
  };
}
