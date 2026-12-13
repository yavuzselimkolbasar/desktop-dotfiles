# The settings every machine can change, as typed and documented NixOS options.
# A host sets them in hosts/<name>/default.nix under `dotfiles = { ... };`.
# Wrong values (e.g. gpu = "nvdia") fail with a clear error at build time.
# `nix build .#docs` renders this file as a reference page.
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
        example = "yavuz";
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
        StyLua, Selene, Lune and darklua (needs `development`)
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

    # Every layer reports to the same place: a desktop notification plus
    # `journalctl -t dots-alert`, summarised by `dots security`.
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
    };
  };
}
