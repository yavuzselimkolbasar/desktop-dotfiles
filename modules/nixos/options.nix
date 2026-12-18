# Options
{ config, lib, ... }:

let
  inherit (lib) mkOption mkEnableOption types;

  enabledByDefault = description: mkEnableOption description // { default = true; };
in
{
  options.dotfiles = {
    source = {
      repository = mkOption {
        type = types.nullOr types.str;
        default = "https://github.com/yavuzselimkolbasar/desktop-dotfiles";
        description = ''
          Git repository that `dots update` and the weekly update take the
          configuration from. This machine's own folder (hosts/<name>) is always
          kept. null: only update the flake inputs, never the configuration.
        '';
      };
      branch = mkOption {
        type = types.str;
        default = "main";
        description = "Branch of the repository to follow.";
      };
    };

    user = {
      name = mkOption {
        type = types.strMatching "[a-z_][a-z0-9_-]{0,31}";
        example = "alex";
        description = "Login name of the main user (admin, member of wheel).";
      };
      fullName = mkOption {
        type = types.str;
        default = "";
        description = "Display name of the main user.";
      };
    };

    locale = {
      timezone = mkOption {
        type = types.str;
        default = "UTC";
        example = "Europe/Istanbul";
        description = "IANA timezone.";
      };
      language = mkOption {
        type = types.str;
        default = "en_US.UTF-8";
        description = "System locale.";
      };
      keyboard = {
        layout = mkOption {
          type = types.str;
          default = "us";
          example = "tr";
          description = "XKB keyboard layout, used on the console, in GDM and in GNOME.";
        };
        variant = mkOption {
          type = types.str;
          default = "";
          example = "intl";
          description = "XKB keyboard variant. Empty for the default variant.";
        };
      };
    };

    hardware = {
      cpu = mkOption {
        type = types.enum [
          "intel"
          "amd"
        ];
        description = "CPU vendor: selects microcode and KVM module.";
      };
      gpu = mkOption {
        type = types.enum [
          "intel"
          "amd"
          "nvidia"
        ];
        description = "Main GPU vendor: selects the graphics driver.";
      };
      nvidiaOpen = mkOption {
        type = types.bool;
        default = true;
        description = "Use NVIDIA's open kernel modules. Needs an RTX 20 / GTX 16 series card or newer.";
      };
    };

    kernel = mkOption {
      type = types.str;
      default = "cachyos-latest";
      example = "cachyos-latest-x86_64-v3";
      description = ''
        Kernel to boot. Any CachyOS variant from nix-cachyos-kernel
        (`cachyos-latest`, `cachyos-latest-x86_64-v3`, `cachyos-lts`, ...),
        or `latest` / `default` for the stock NixOS kernels.
      '';
    };

    disk = {
      device = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_XXXX";
        description = ''
          Disk that disko partitions (ESP + LUKS2 + btrfs subvolumes).
          null means the disk is not managed here: then hardware.nix must
          define `fileSystems` itself (machines installed by hand).
        '';
      };
      encrypt = enabledByDefault "LUKS2 full-disk encryption";
      tpmUnlock = enabledByDefault ''
        unlocking the encrypted disk with the TPM at boot, without typing the
        passphrase. It needs Secure Boot and a TPM key added once with
        `sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/disk/by-partlabel/disk-main-root`;
        until then, and whenever the TPM refuses (Secure Boot turned off or its
        keys changed), the passphrase prompt appears as before
      '';
      extraMounts = mkOption {
        type = types.attrsOf types.attrs;
        default = { };
        example = {
          "/mnt/games" = {
            device = "/dev/disk/by-uuid/XXXX";
            fsType = "ntfs3";
            options = [
              "uid=1000"
              "gid=100"
            ];
          };
        };
        description = "Extra filesystems. `nofail` and `x-gvfs-show` are added automatically.";
      };
    };

    boot = {
      secureBoot = enabledByDefault "Secure Boot with lanzaboote (keys are generated and enrolled automatically)";
      windows = mkEnableOption "Windows dual-boot helpers (`dots windows`, Ctrl+Alt+W)";
    };

    desktop = {
      monitors = mkOption {
        type = types.nullOr types.path;
        default = null;
        example = lib.literalExpression "./monitors.xml";
        description = ''
          A monitors.xml (what Settings → Displays saves in
          ~/.config/monitors.xml) for the login screen, so it uses the same
          primary monitor and layout as the desktop. Copy the file into the
          host folder after changing the displays. null: the login screen
          picks a monitor itself.
        '';
      };
      windowPlacement = mkOption {
        type = types.attrsOf (
          types.submodule {
            options = {
              connector = mkOption {
                type = types.str;
                example = "DP-1";
                description = "Monitor connector, as in monitors.xml.";
              };
              x = mkOption {
                type = types.numbers.between 0 1;
                default = 0;
                description = "Left edge, as a fraction of the monitor's usable width.";
              };
              y = mkOption {
                type = types.numbers.between 0 1;
                default = 0;
                description = "Top edge, as a fraction of the monitor's usable height.";
              };
              width = mkOption {
                type = types.numbers.between 0 1;
                default = 1;
                description = "Width, as a fraction of the monitor's usable width.";
              };
              height = mkOption {
                type = types.numbers.between 0 1;
                default = 1;
                description = "Height, as a fraction of the monitor's usable height.";
              };
            };
          }
        );
        default = { };
        example = lib.literalExpression ''
          {
            brave-origin = { connector = "DP-1"; width = 0.5; };
            vesktop = { connector = "DP-1"; x = 0.5; width = 0.5; };
          }
        '';
        description = ''
          Where app windows open, by window class (StartupWMClass in the app's
          .desktop file; on Wayland the app id). Every new main window of the
          app is moved there; dialogs and popups are left alone.
        '';
      };
    };

    network.nextdnsProfile = mkOption {
      type = types.nullOr (types.strMatching "[a-zA-Z0-9]+");
      default = null;
      example = "abc123";
      description = "NextDNS profile ID for encrypted DNS. null uses Quad9.";
    };

    network.tailscale = enabledByDefault ''
      Tailscale, a private network between your devices (game streaming from
      anywhere, SSH). Inactive until `sudo tailscale up --accept-dns=false`;
      no logs are sent to Tailscale
    '';
    network.mullvad = enabledByDefault ''
      Mullvad VPN: the daemon, the desktop app and a switch in GNOME's quick
      settings. Off until you log in with your account number in the app
    '';
    network.tailscaleGameModeOnly = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Connect Tailscale only while Steam's Game Mode runs (for streaming from
        outside the home), and disconnect it again back on the desktop. Needs
        `network.tailscale` and `features.gaming`; log in once with
        `sudo tailscale up --accept-dns=false`.
      '';
    };

    features = {
      gaming = enabledByDefault "Steam, Proton-GE, gamescope and gamemode";
      hardening = enabledByDefault "kernel and network hardening";
      autoUpgrade = enabledByDefault "the weekly automatic update (applied on the next reboot)";

      streaming = enabledByDefault ''
        game streaming to Moonlight or Artemis with Sunshine (the host Apollo is
        built on), running only while in Game Mode and reachable only from local
        and private networks (needs gaming)
      '';

      development = enabledByDefault ''
        developer tools: VSCodium with extensions, Git and GitHub CLI, direnv,
        Nix language tools, Podman and Distrobox for other distros' toolchains
      '';
      roblox = enabledByDefault ''
        Roblox development: Studio (through Vinegar), Rojo, Wally, Luau LSP,
        StyLua, Selene, Lune and darklua; `roblox-check` for types, lint and
        formatting, and Studio's MCP server for AI tools (`roblox-studio-mcp`,
        with `ai`) (needs `development`)
      '';
      ai = enabledByDefault ''
        AI coding: Claude Code, OpenCode, Codex and Gemini CLIs, the Claude Code
        and Continue editor extensions, and Ollama for local models on the GPU
      '';
      apple = enabledByDefault ''
        Apple development: Swift 6 with SourceKit-LSP, xtool to build, sign and
        install iOS apps from Linux, and iPhone/iPad USB tools (needs `development`)
      '';
    };

    security = {
      antivirus = {
        enable = enabledByDefault "ClamAV with signature updates every 4 hours and a weekly full scan (uses about 1.5 GB of RAM)";
        realtime = enabledByDefault ''
          real-time protection: every file in your home folder is scanned when
          opened, and infected ones are blocked and moved to quarantine
          (caches, installed games, Flatpak apps and containers excepted)
        '';
        realtimeExclude = mkOption {
          type = types.listOf types.str;
          default = [ ];
          example = [ "Developer/big-project/node_modules" ];
          description = "More folders in your home folder, relative to it, that real-time protection skips (e.g. huge build folders that would slow down).";
        };
      };
      appFirewall = enabledByDefault ''
        OpenSnitch: asks before any program connects to the internet for the
        first time. System services are allowed; your answers are remembered
      '';
      intrusionDetection = enabledByDefault "Falco: watches system calls for suspicious behaviour (eBPF)";
      ransomwareTraps = enabledByDefault ''
        hidden decoy files in the home folders. A program that modifies,
        renames or deletes one is paused at once and you are alerted
      '';
      honeypots = enabledByDefault ''
        credential honeypots: fake cloud keys, SSH key, crypto wallet and git
        token where info-stealers look first. A program that opens one is
        paused at once and you are alerted
      '';
      apparmor = enabledByDefault "the AppArmor security module and its profiles";
      sandboxFlatpaks = enabledByDefault "stricter Flatpak sandboxes: no app gets the whole home folder unless granted";
      flatpakHostAccess = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "page.kramo.Cartridges" ];
        description = ''
          Flatpak apps (by ID) that may run commands outside their sandbox
          (`flatpak-spawn --host`), which game launchers such as Cartridges need
          to start games. Such an app, or anything that takes it over, can then
          do anything you can: grant it only to apps you trust.
        '';
      };
    };

    vodka = {
      gameDir = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/run/media/alex/Games/My Game/game";
        description = ''
          Folder holding the title's game_scarlett_master.exe. Setting it turns
          on the `vodka-sandbox` command (needs `features.gaming`). VODKA and
          Microsoft's shader compiler are downloaded at a pinned version and
          checksum: enabling this accepts the Microsoft Windows SDK license.
          null: off.
        '';
      };
      name = mkOption {
        type = types.strMatching "[^\"\n]+";
        default = "VODKA";
        example = "My Game";
        description = ''
          Title in Steam and Cartridges (`vodka-sandbox --shortcuts`): one entry
          with your saves and one, "<name> Story", with saves of its own.
        '';
      };
      dataDir = mkOption {
        type = types.str;
        default = "Games/vodka-sandbox";
        description = ''
          Folder in your home for the sandbox's private home (Proton prefix,
          saves, caches) and optional runtimes (DLSS, FSR, XeSS, SDL3...).
        '';
      };
      settings = mkOption {
        type = types.attrsOf types.str;
        default = { };
        example = {
          LARP_RESOLUTION = "2560x1440";
          LARP_RT = "hardware";
          VODKA_GAME_ARGS = "-skipToIIS";
        };
        description = ''
          Environment for the game (VODKA's LARP_* settings, VODKA_CONSOLE,
          VODKA_GAME_ARGS). In-game picture settings stay in each save folder.
        '';
      };
      mods = mkOption {
        type = types.bool;
        default = false;
        description = ''
          The reviewed mods (modules/home/apps/vodka/mods.nix): VISE with its
          scripts and plugins, native mods, Menyoo and the Discord Rich
          Presence helper, pinned by checksum. The game folder gets a writable
          layer in `dataDir`/runner for their settings and logs.
        '';
      };
      network = mkOption {
        type = types.enum [
          "none"
          "mullvad"
        ];
        default = "none";
        description = ''
          Internet for the sandbox. "none": no network. "mullvad": a Mullvad
          WireGuard tunnel of the game's own, whether or not the system's
          Mullvad is on; nothing else is affected, and the game can't reach
          the internet around it. Set it up once with `vodka-vpn-setup`.
          Needs `network.mullvad` and `security.appFirewall`.
        '';
      };
    };

    backup = {
      snapshots = mkOption {
        type = types.bool;
        default = config.dotfiles.disk.device != null;
        defaultText = lib.literalExpression "config.dotfiles.disk.device != null";
        description = ''
          Btrfs snapshots with snapper: `/home` every hour, `/` every day.
          Snapshots are read-only, so ransomware running as your user cannot
          change them. Browse them in `/home/.snapshots`.
        '';
      };
      offline = {
        enable = enabledByDefault ''
          encrypted offline backups with restic. Plug in a drive labelled
          `DOTS-BACKUP` (`dots backup prepare`) and the backup runs by itself;
          the drive is not mounted at any other time
        '';
        extraPaths = mkOption {
          type = types.listOf types.str;
          default = [ ];
          example = [ "/mnt/games/saves" ];
          description = "Paths to back up in addition to /home, /etc/nixos and the Secure Boot keys.";
        };
      };
      drive = {
        uuid = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "0123456789ABCDEF";
          description = ''
            UUID of a second internal drive (`lsblk -o NAME,UUID,LABEL`) for a
            daily encrypted restic backup of the same folders as the offline
            backup, with the same password. The drive stays connected, so
            ransomware could reach it: keep the offline backup as well. null: off.
          '';
        };
        folder = mkOption {
          type = types.strMatching "[A-Za-z0-9._-]+";
          default = "DotsBackup";
          description = "Folder on that drive holding the restic repository.";
        };
      };
    };
  };
}
