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

    features = {
      gaming = true;
      hardening = true;
      autoUpgrade = true;
    };
  };

  # The NixOS release this machine was installed with. Never change it.
  system.stateVersion = "26.05";
}
