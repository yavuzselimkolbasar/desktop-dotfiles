# The desktop's one design. The login screen, GNOME Shell, GTK and libadwaita
# apps, Qt apps, Flatpaks and the cursor everywhere read their look from here,
# so changing a line below changes it in every place at once.
pkgs: {
  # Dark, with a blue accent that matches the Marble shell theme.
  colorScheme = "dark";
  accent = "blue";
  shellTheme = "Marble-blue-dark";

  # GTK 3 apps (libadwaita apps follow colorScheme and accent by themselves).
  gtk = {
    name = "adw-gtk3-dark";
    package = pkgs.adw-gtk3;
  };

  icons = {
    name = "Colloid-Dark";
    package = pkgs.colloid-icon-theme;
    folders = [
      "Colloid"
      "Colloid-Dark"
    ]; # the theme and the one it inherits from
  };

  cursor = {
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
  };

  # System sounds (notifications, alerts, volume): KDE Plasma's Ocean set,
  # softer than the freedesktop default "water drop" ones.
  sounds = {
    name = "ocean";
    package = pkgs.kdePackages.ocean-sound-theme;
  };

  fonts = {
    ui = {
      name = "Inter Italic";
      size = 11;
    };
    document = {
      name = "Inter Italic";
      size = 12;
    };
    mono = {
      name = "Adwaita Mono";
      size = 11;
    };
    # Fallbacks for apps that don't ask GNOME (Qt, Electron, browsers).
    families = {
      sansSerif = [
        "Inter"
        "Noto Sans"
      ];
      serif = [ "Noto Serif" ];
      monospace = [
        "Adwaita Mono"
        "Noto Sans Mono"
      ];
      emoji = [ "Noto Color Emoji" ];
    };
    packages = with pkgs; [
      inter
      adwaita-fonts
      noto-fonts
      noto-fonts-color-emoji
    ];
  };

  # Files in /run/current-system/sw/share/backgrounds/gnome.
  wallpaper = {
    light = "blobs-l.svg";
    dark = "blobs-d.svg";
    color = "#241f31";
  };
}
