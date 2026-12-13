# Apps from Flathub, grouped by purpose. Installed in the background after login
# and updated daily.
{ lib, osConfig, ... }:

let
  groups = {
    internet = [
      "com.brave.Browser"
      "org.gnome.Epiphany"
      "dev.vencord.Vesktop" # Discord, open source: screen sharing with audio on Wayland
      "org.qbittorrent.qBittorrent"
    ];

    security = [
      "com.bitwarden.desktop"
      "io.ente.auth"
      "com.github.tchx84.Flatseal"
    ];

    development = [
      "com.jeffser.Alpaca"
      "com.termius.Termius"
    ];

    media = [
      "org.gnome.Showtime" # GNOME's video player
      "org.kde.audiotube"
    ];

    system = [
      "io.github.kolunmi.Bazaar"
      "io.missioncenter.MissionCenter" # CPU, GPU, memory, disks, apps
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
      "com.heroicgameslauncher.hgl" # Epic Games and GOG, with the EAC and BattlEye runtimes for Proton
    ];
  };

  features = osConfig.dotfiles.features;
  enabledGroups =
    removeAttrs groups (lib.optional (!features.gaming) "gaming")
    // lib.optionalAttrs (features.development && features.roblox) {
      roblox = [ "org.vinegarhq.Vinegar" ]; # Roblox Studio
    };

  # Read-only access to the desktop's theme, icons, cursor and fonts, so Flatpak
  # apps look like the rest of the desktop (../gnome/appearance.nix links them
  # here). Those links point into /nix/store, which holds no secrets.
  themeFiles = [
    "~/.icons:ro"
    "~/.themes:ro"
    "xdg-data/fonts:ro"
    "/nix/store:ro"
  ];
  hostHidden = [
    "!home"
    "!host"
    "!host-os"
    "!host-etc"
  ];
  sandboxed = osConfig.dotfiles.security.sandboxFlatpaks;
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
    overrides.settings = lib.recursiveUpdate (lib.optionalAttrs sandboxed (
      {
        global.Context.sockets = [ "!ssh-auth" ];
        # `flatpak-spawn --host` runs anything outside the sandbox: closed by default.
        global."Session Bus Policy"."org.freedesktop.Flatpak" = "none";

        # Tools that genuinely work on arbitrary files.
        "io.github.kolunmi.Bazaar"."Session Bus Policy"."org.freedesktop.Flatpak" = "talk"; # app store
        "com.termius.Termius".Context.filesystems = [ "~/.ssh:ro" ];
      }
      // lib.optionalAttrs features.gaming (
        lib.genAttrs [ "net.davidotek.pupgui2" "io.github.Foldex.AdwSteamGtk" "page.kramo.Cartridges" "com.heroicgameslauncher.hgl" ] (_: {
          Context.filesystems = [
            "~/.steam"
            "~/.local/share/Steam"
          ];
        })
      )
    )) { global.Context.filesystems = themeFiles ++ lib.optionals sandboxed hostHidden; };
  };
}
