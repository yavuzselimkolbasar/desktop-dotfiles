{ ... }:

{
  dconf.settings = {
    "org/gnome/shell" = {
      favorite-apps = [
        "org.gnome.Nautilus.desktop"
        "com.brave.Browser.desktop"
        "com.discordapp.Discord.desktop"
        "org.kde.audiotube.desktop"
        "page.kramo.Cartridges.desktop"
      ];
      last-selected-power-profile = "performance";
    };

    "org/gnome/shell/app-switcher".current-workspace-only = false;

    "org/gnome/desktop/app-folders".folder-children = [
      "System"
      "Utilities"
    ];
    "org/gnome/desktop/app-folders/folders/System" = {
      name = "X-GNOME-Shell-System.directory";
      translate = true;
      apps = [
        "org.gnome.DiskUtility.desktop"
        "org.gnome.tweaks.desktop"
      ];
    };
    "org/gnome/desktop/app-folders/folders/Utilities" = {
      name = "X-GNOME-Shell-Utilities.directory";
      translate = true;
      apps = [ "org.gnome.font-viewer.desktop" ];
    };

    "org/gnome/desktop/search-providers" = {
      enabled = [
        "com.jeffser.Alpaca.desktop"
        "io.github.kolunmi.Bazaar.desktop"
        "page.kramo.Cartridges.desktop"
      ];
      disabled = [
        "org.gnome.Settings.desktop"
        "org.gnome.Software.desktop"
      ];
      sort-order = [
        "org.gnome.Settings.desktop"
        "org.gnome.Contacts.desktop"
        "org.gnome.Nautilus.desktop"
      ];
    };
  };
}
