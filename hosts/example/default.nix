# Example machine. The installer writes a file like this for each new machine.
# Every option is documented in docs/options.md (`nix build .#docs`).
{
  imports = [ ./hardware.nix ];

  dotfiles = {
    user = {
      name = "user";
      fullName = "Example User";
    };

    locale = {
      timezone = "Europe/Istanbul";
      keyboard.layout = "us";
    };

    hardware = {
      cpu = "intel";
      gpu = "nvidia";
      nvidiaOpen = true;
    };

    kernel = "cachyos-latest";

    disk = {
      device = "/dev/disk/by-id/nvme-EXAMPLE_DISK";
      encrypt = true;
    };

    boot = {
      secureBoot = true;
      windows = true;
    };

    network.nextdnsProfile = null; # Quad9

    security = {
      antivirus = {
        enable = true;
        realtime = true; # scan Downloads, Desktop, Documents when opened
      };
      appFirewall = true; # OpenSnitch: ask before programs go online
      intrusionDetection = true; # Falco
      ransomwareTraps = true;
      honeypots = true; # fake secrets that catch info-stealers
      apparmor = true;
      sandboxFlatpaks = true;
    };

    backup = {
      snapshots = true; # hourly btrfs snapshots of /home
      offline.enable = true; # restic to a USB drive labelled DOTS-BACKUP
    };
    features = {
      gaming = true;
      streaming = true;
      hardening = true;
      autoUpgrade = true;
      development = true;
      roblox = true;
      ai = true;
      apple = true;
    };
  };

  # The NixOS release this machine was installed with. Never change it.
  system.stateVersion = "26.05";
}
