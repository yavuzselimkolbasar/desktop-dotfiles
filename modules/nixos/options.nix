# The settings every machine can change, as typed and documented NixOS options.
# A host sets them in hosts/<name>/default.nix under `dotfiles = { ... };`.
# Wrong values (e.g. gpu = "nvdia") fail with a clear error at build time.
# `nix build .#docs` renders this file as a reference page.
{ lib, ... }:

let
  inherit (lib) mkOption mkEnableOption types;

  enabledByDefault = description: mkEnableOption description // { default = true; };
in
{
  options.dotfiles = {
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

    features = {
      gaming = enabledByDefault "Steam, Proton-GE, gamescope and gamemode";
      hardening = enabledByDefault "kernel and network hardening";
      autoUpgrade = enabledByDefault "the weekly automatic update (applied on the next reboot)";
    };
  };
}
