# Default values for every host. Each hosts/<name>/vars.nix overrides these.
# The installer writes vars.nix for you; you only edit this by hand if you
# want to change the defaults for all machines.
{
  username = "user";
  fullName = "";

  timezone = "UTC";
  locale = "en_US.UTF-8";
  keyboard = "us"; # XKB layout, e.g. "us", "tr", "de"
  keyboardVariant = ""; # XKB variant, e.g. "intl", "f"

  cpu = "intel"; # intel | amd
  gpu = "intel"; # intel | amd | nvidia
  nvidiaOpen = true; # open kernel modules: RTX 20 / GTX 16 series and newer

  # Kernel: any CachyOS variant ("cachyos-latest", "cachyos-latest-x86_64-v3",
  # "cachyos-lts", ...), or "latest" / "default" for the stock NixOS kernels.
  kernel = "cachyos-latest";

  # Disk layout (managed by disko). Set useDisko = false on machines that were
  # installed by hand; then hardware-configuration.nix must define fileSystems.
  useDisko = true;
  disk = null; # e.g. "/dev/disk/by-id/nvme-Samsung_SSD_980_..."
  encrypt = true; # LUKS2 full-disk encryption

  secureBoot = true; # lanzaboote, keys are generated and enrolled automatically
  dualBoot = false; # adds the `winboot` command

  # DNS over TLS. null = Quad9, otherwise your NextDNS profile ID.
  nextdnsProfile = null;

  autoUpgrade = true; # weekly update, applied on next reboot

  # Extra disks, e.g.
  # extraDisks."/mnt/games" = { device = "/dev/disk/by-uuid/..."; fsType = "ntfs3"; options = [ "uid=1000" "gid=100" ]; };
  extraDisks = { };

  stateVersion = "26.05";
}
