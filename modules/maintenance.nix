{ config, lib, hostConfig, ... }:

{
  # Weekly: update flake inputs, build, and make the result the default for the
  # NEXT boot. Never reboots or shuts down by itself.
  system.autoUpgrade = lib.mkIf hostConfig.autoUpgrade {
    enable = true;
    flake = "/etc/nixos";
    operation = "boot";
    dates = "Sun 04:10";
    persistent = true;
    randomizedDelaySec = "45min";
    allowReboot = false;
    flags = [ "--print-build-logs" ];
  };

  systemd.services.nixos-upgrade.preStart = lib.mkIf hostConfig.autoUpgrade ''
    ${lib.getExe config.nix.package} flake update --flake /etc/nixos
  '';
}
