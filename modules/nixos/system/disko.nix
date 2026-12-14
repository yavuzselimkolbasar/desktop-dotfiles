# Declarative disk layout. The installer uses it to partition the disk and
# NixOS uses it to generate fileSystems and the LUKS unlock settings.
#
#   GPT
#   ├─ ESP   1 GiB  vfat   /boot
#   └─ root  rest   LUKS2 (optional) → btrfs
#                    ├─ @      /
#                    ├─ @home  /home
#                    ├─ @nix   /nix
#                    └─ @log   /var/log
{ config, lib, ... }:

let
  cfg = config.dotfiles.disk;

  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [
      "compress=zstd:1" # fast NVMe: level 1 saves nearly as much space for far less CPU
      "noatime"
    ];
  };

  btrfs = {
    type = "btrfs";
    extraArgs = [
      "-f"
      "-L"
      "nixos"
    ];
    subvolumes = {
      "@" = subvolume "/";
      "@home" = subvolume "/home";
      "@nix" = subvolume "/nix";
      "@log" = subvolume "/var/log";
    };
  };

  luks = {
    type = "luks";
    name = "cryptroot";
    passwordFile = "/tmp/disk-password"; # read only while the installer formats
    settings = {
      allowDiscards = true;
      bypassWorkqueues = true; # lower latency on SSDs
      # Try the TPM first. It only releases the key when Secure Boot is on with
      # the same keys (PCR 7), so the disk opens without typing on this PC
      # but not after booting something else. No TPM key enrolled yet, or
      # refused: the passphrase prompt, as before.
      crypttabExtraOpts = lib.optional (
        cfg.tpmUnlock && config.dotfiles.boot.secureBoot
      ) "tpm2-device=auto";
    };
    content = btrfs;
  };
in
lib.mkIf (cfg.device != null) {
  disko.devices.disk.main = {
    type = "disk";
    inherit (cfg) device;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [
              "fmask=0077"
              "dmask=0077"
            ];
          };
        };
        root = {
          size = "100%";
          content = if cfg.encrypt then luks else btrfs;
        };
      };
    };
  };
}
