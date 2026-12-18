# Flatpak apps
{
  config,
  lib,
  osConfig,
  ...
}:

let
  groups = {
    internet = [
      "dev.vencord.Vesktop"
      "org.qbittorrent.qBittorrent"
    ];

    security = [
      "com.bitwarden.desktop"
      "io.ente.auth"
      "com.github.tchx84.Flatseal"
    ];

    media = [
      "org.gnome.Showtime"
      "org.blender.Blender"
      "md.obsidian.Obsidian"
    ];

    system = [
      "io.github.kolunmi.Bazaar"
      "io.missioncenter.MissionCenter"
      "org.gnome.font-viewer"
      "io.github.sitraorg.sitra"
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

  features = osConfig.dotfiles.features;
  enabledGroups =
    removeAttrs groups (lib.optional (!features.gaming) "gaming")
    // lib.optionalAttrs features.development {
      development = [ "com.termius.Termius" ];
    }
    // lib.optionalAttrs (features.development && features.ai) {
      ai = [ "com.jeffser.Alpaca" ];
    }
    // lib.optionalAttrs (features.development && features.roblox) {
      roblox = [ "org.vinegarhq.Vinegar" ];
    };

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
      onCalendar = "daily";
    };

    overrides.settings = lib.foldl' lib.recursiveUpdate { } [
      (lib.optionalAttrs sandboxed (
        {
          global.Context.sockets = [ "!ssh-auth" ];
          global."Session Bus Policy"."org.freedesktop.Flatpak" = "none";

          "io.github.kolunmi.Bazaar"."Session Bus Policy"."org.freedesktop.Flatpak" = "talk";

          "org.blender.Blender".Context = {
            filesystems = [
              "xdg-documents"
              "xdg-download"
            ];
            devices = [ "all" ];
          };

          "md.obsidian.Obsidian".Context = {
            filesystems = [ "xdg-documents" ];
          };
        }
        // lib.optionalAttrs features.gaming (
          lib.genAttrs [ "net.davidotek.pupgui2" "io.github.Foldex.AdwSteamGtk" ] (_: {
            Context.filesystems = [
              "~/.steam"
              "~/.local/share/Steam"
            ];
          })
          // {
            "page.kramo.Cartridges".Context.filesystems = [
              "~/.steam:ro"
              "~/.local/share/Steam:ro"
            ];
          }
        )
      ))
      (lib.optionalAttrs sandboxed (
        lib.genAttrs osConfig.dotfiles.security.flatpakHostAccess (_: {
          "Session Bus Policy"."org.freedesktop.Flatpak" = "talk";
        })
      ))
      { global.Context.filesystems = themeFiles ++ lib.optionals sandboxed hostHidden; }
      (lib.optionalAttrs features.ai {
        "org.blender.Blender".Environment.BLENDER_USER_SCRIPTS =
          "${config.home.homeDirectory}/.var/app/org.blender.Blender/data/scripts";
      })
    ];
  };

  systemd.user.services.flatpak-managed-install.Service = {
    Nice = 19;
    IOSchedulingClass = "idle";
  };

  xdg.dataFile."applications/dev.vencord.Vesktop.desktop".text = ''
    [Desktop Entry]
    Name=Vesktop
    GenericName=Internet Messenger
    Comment=Vesktop is a custom Discord desktop app
    Exec=flatpak run --branch=stable --arch=x86_64 --command=startvesktop --file-forwarding dev.vencord.Vesktop @@u %U @@
    Icon=discord
    Terminal=false
    Type=Application
    Categories=Network;
    Keywords=discord;vencord;electron;chat;
    MimeType=x-scheme-handler/discord;
    StartupWMClass=vesktop
    X-Flatpak=dev.vencord.Vesktop
  '';
}
