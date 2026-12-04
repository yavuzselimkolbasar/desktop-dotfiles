# Declarative disk layout, used by the installer to partition the disk and by
# NixOS to generate fileSystems / LUKS settings.
#
#   GPT
#   ├─ ESP   1 GiB  vfat   /boot
#   └─ root  rest   LUKS2 (optional) → btrfs
#                    ├─ @      /
#                    ├─ @home  /home
#                    ├─ @nix   /nix
#                    └─ @log   /var/log
{ lib, hostConfig, ... }:

let
  mountOptions = [
    "compress=zstd"
    "noatime"
  ];

  btrfs = {
    type = "btrfs";
    extraArgs = [
      "-f"
      "-L"
      "nixos"
    ];
    subvolumes = {
      "@" = {
        mountpoint = "/";
        inherit mountOptions;
      };
      "@home" = {
        mountpoint = "/home";
        inherit mountOptions;
      };
      "@nix" = {
        mountpoint = "/nix";
        inherit mountOptions;
      };
      "@log" = {
        mountpoint = "/var/log";
        inherit mountOptions;
      };
    };
  };
in
lib.mkIf hostConfig.useDisko {
  disko.devices.disk.main = {
    type = "disk";
    device = hostConfig.disk;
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
          content =
            if hostConfig.encrypt then
              {
                type = "luks";
                name = "cryptroot";
                # Only read while the installer formats the disk; never stored.
                passwordFile = "/tmp/disk-password";
                settings.allowDiscards = true;
                content = btrfs;
              }
            else
              btrfs;
        };
      };
    };
  };
}
