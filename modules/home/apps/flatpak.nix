# Apps from Flathub, grouped by purpose. Installed in the background after login
# and updated weekly.
{ lib, osConfig, ... }:

let
  groups = {
    internet = [
      "com.brave.Browser"
      "org.gnome.Epiphany"
      "com.discordapp.Discord"
      "org.qbittorrent.qBittorrent"
    ];

    security = [
      "com.bitwarden.desktop"
      "io.ente.auth"
      "com.github.tchx84.Flatseal"
    ];

    development = [
      "com.vscodium.codium"
      "com.jeffser.Alpaca"
    ];

    media = [
      "org.gnome.Totem"
      "org.kde.audiotube"
    ];

    system = [
      "io.github.kolunmi.Bazaar"
      "org.gnome.font-viewer"
      "io.github.sitraorg.sitra"
      "io.github.eminfedar.vaktisalah-gtk-rs"
    ];

    gaming = [
      "page.kramo.Cartridges"
      "org.prismlauncher.PrismLauncher"
      "org.vinegarhq.Sober"
      "net.davidotek.pupgui2"
      "io.github.Foldex.AdwSteamGtk"
    ];
  };

  enabledGroups = removeAttrs groups (lib.optional (!osConfig.dotfiles.features.gaming) "gaming");
in
{
  services.flatpak = {
    enable = true;
    remotes = [
      {
        name = "flathub";
        location = "https://dl.flathub.org/repo/flathub.flatpakrepo";
      }
    ];
    packages = lib.concatLists (lib.attrValues enabledGroups);
    update.auto = {
      enable = true;
      onCalendar = "weekly";
    };
  };
}
