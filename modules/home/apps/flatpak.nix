# Apps from Flathub, grouped by purpose. Installed in the background after login
# and updated daily.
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
      "com.termius.Termius"
      "org.filezillaproject.Filezilla"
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
      "com.usebottles.bottles"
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
      onCalendar = "daily"; # browser security fixes arrive quickly
    };

    # Tighter bubblewrap sandboxes: no app sees the whole home folder or host
    # filesystem, even if it asks for it. Apps keep the specific folders they
    # request (Downloads, Pictures, ...). Grant more per app below, or in Flatseal.
    overrides.settings = lib.mkIf osConfig.dotfiles.security.sandboxFlatpaks (
      {
        global.Context.filesystems = [
          "!home"
          "!host"
          "!host-os"
          "!host-etc"
        ];
        global.Context.sockets = [ "!ssh-auth" ];
        # `flatpak-spawn --host` runs anything outside the sandbox: closed by default.
        global."Session Bus Policy"."org.freedesktop.Flatpak" = "none";

        # Tools that genuinely work on arbitrary files.
        "com.vscodium.codium" = {
          Context.filesystems = [ "home" ];
          "Session Bus Policy"."org.freedesktop.Flatpak" = "talk"; # integrated terminal
        };
        "io.github.kolunmi.Bazaar"."Session Bus Policy"."org.freedesktop.Flatpak" = "talk"; # app store
        "org.filezillaproject.Filezilla".Context.filesystems = [ "home" ];
        "com.termius.Termius".Context.filesystems = [ "~/.ssh:ro" ];
      }
      // lib.optionalAttrs osConfig.dotfiles.features.gaming (
        lib.genAttrs [ "net.davidotek.pupgui2" "io.github.Foldex.AdwSteamGtk" "page.kramo.Cartridges" ] (_: {
          Context.filesystems = [
            "~/.steam"
            "~/.local/share/Steam"
          ];
        })
      )
    );
  };
}
