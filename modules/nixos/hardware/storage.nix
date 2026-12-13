{ config, lib, ... }:

{
  services.fstrim.enable = true;
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };
  # zswap would compress pages once more before they reach zram.
  boot.kernelParams = [ "zswap.enabled=0" ];

  fileSystems = lib.mapAttrs (
    _: mount:
    mount
    // {
      options = (mount.options or [ ]) ++ [
        "nofail"
        "x-gvfs-show"
      ];
    }
  ) config.dotfiles.disk.extraMounts;
}
