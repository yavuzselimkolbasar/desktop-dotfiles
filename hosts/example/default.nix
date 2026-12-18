# Host: example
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

    network.nextdnsProfile = null;

    security = {
      antivirus = {
        enable = true;
        realtime = true;
      };
      appFirewall = true;
      intrusionDetection = true;
      ransomwareTraps = true;
      honeypots = true;
      apparmor = true;
      sandboxFlatpaks = true;
    };

    backup = {
      snapshots = true;
      offline.enable = true;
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

  system.stateVersion = "26.05";
}
