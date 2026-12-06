{ ... }:

let
  wallpaper = name: "file:///run/current-system/sw/share/backgrounds/gnome/${name}";
in
{
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      gtk-theme = "adw-gtk3-dark";
      icon-theme = "Colloid-Dark";
      cursor-theme = "Bibata-Modern-Classic";
      font-name = "Inter Italic 11";
      document-font-name = "Inter Italic 12";
      clock-format = "12h";
      clock-show-weekday = true;
      enable-animations = true;
      enable-hot-corners = false;
      gtk-enable-primary-paste = false;
    };

    "org/gnome/shell/extensions/user-theme".name = "Marble-blue-dark";

    "org/gnome/desktop/background" = {
      picture-uri = wallpaper "blobs-l.svg";
      picture-uri-dark = wallpaper "blobs-d.svg";
      picture-options = "zoom";
      color-shading-type = "solid";
      primary-color = "#241f31";
      secondary-color = "#000000";
    };

    "org/gnome/desktop/screensaver" = {
      picture-uri = wallpaper "blobs-l.svg";
      picture-options = "zoom";
      color-shading-type = "solid";
      primary-color = "#241f31";
      secondary-color = "#000000";
    };
  };
}
