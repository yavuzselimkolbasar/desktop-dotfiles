# Theme
pkgs: {
  colorScheme = "dark";
  accent = "blue";
  shellTheme = "Marble-blue-dark";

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
    ];
  };

  cursor = {
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
  };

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

  wallpaper = {
    light = "blobs-l.svg";
    dark = "blobs-d.svg";
    color = "#241f31";
  };
}
