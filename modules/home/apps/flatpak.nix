# Apps from Flathub, grouped by purpose. Installed in the background after login
# and updated daily.
{ config, lib, osConfig, ... }:

let
  groups = {
    internet = [
      "dev.vencord.Vesktop" # Discord, open source: screen sharing with audio on Wayland
      "org.qbittorrent.qBittorrent"
    ];

    security = [
      "com.bitwarden.desktop"
      "io.ente.auth"
      "com.github.tchx84.Flatseal"
    ];

    media = [
      "org.gnome.Showtime" # GNOME's video player
      "org.blender.Blender" # 3D modelling (official build: Cycles renders on the NVIDIA GPU)
      "md.obsidian.Obsidian" # notes: Markdown vaults (e.g. a game project's design notes)
    ];

    system = [
      "io.github.kolunmi.Bazaar"
      "io.missioncenter.MissionCenter" # CPU, GPU, memory, disks, apps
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
      development = [ "com.termius.Termius" ]; # SSH client
    }
    // lib.optionalAttrs (features.development && features.ai) {
      ai = [ "com.jeffser.Alpaca" ]; # chat with the local Ollama models
    }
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
    overrides.settings = lib.foldl' lib.recursiveUpdate { } [
      (lib.optionalAttrs sandboxed (
        {
          global.Context.sockets = [ "!ssh-auth" ];
          # `flatpak-spawn --host` runs anything outside the sandbox: closed by default.
          global."Session Bus Policy"."org.freedesktop.Flatpak" = "none";

          # The app store installs and updates other apps through Flatpak itself.
          "io.github.kolunmi.Bazaar"."Session Bus Policy"."org.freedesktop.Flatpak" = "talk";
          # Termius keeps its own keys: no access to ~/.ssh (where the honeypot key is).

          # Blender asks for the whole disk; it gets Documents (game projects,
          # e.g. Roblox models to import in Studio) and Downloads (assets).
          # devices=all: CUDA/OptiX rendering needs /dev/nvidia*, not just dri.
          "org.blender.Blender".Context = {
            filesystems = [
              "xdg-documents"
              "xdg-download"
            ];
            devices = [ "all" ];
          };

          # Obsidian asks for the whole home folder; vaults live in Documents.
          "md.obsidian.Obsidian".Context = {
            filesystems = [ "xdg-documents" ];
          };
        }
        // lib.optionalAttrs features.gaming (
          # Installing Proton versions and Steam skins needs write access;
          # Cartridges only reads the game list.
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
      # Apps you allowed to run commands outside their sandbox
      # (dotfiles.security.flatpakHostAccess), e.g. a game launcher.
      (lib.optionalAttrs sandboxed (
        lib.genAttrs osConfig.dotfiles.security.flatpakHostAccess (_: {
          "Session Bus Policy"."org.freedesktop.Flatpak" = "talk";
        })
      ))
      { global.Context.filesystems = themeFiles ++ lib.optionals sandboxed hostHidden; }
      # Blender reads its add-ons and startup scripts from a fixed folder managed
      # by ./blender-mcp (the per-version one changes with every Flatpak update).
      (lib.optionalAttrs features.ai {
        "org.blender.Blender".Environment.BLENDER_USER_SCRIPTS = "${config.home.homeDirectory}/.var/app/org.blender.Blender/data/scripts";
      })
    ];
  };

  # Installing and updating apps happens in the background, at idle priority.
  systemd.user.services.flatpak-managed-install.Service = {
    Nice = 19;
    IOSchedulingClass = "idle";
  };

  # Vesktop's own icon is a Discord logo on a pride-flag background. This
  # launcher, under the same name in ~/.local/share/applications, replaces the
  # one the Flatpak exports (that folder is read before Flatpak's) and only
  # swaps the icon for the plain Discord logo from the icon theme; the rest is
  # copied from the Flatpak's launcher.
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
