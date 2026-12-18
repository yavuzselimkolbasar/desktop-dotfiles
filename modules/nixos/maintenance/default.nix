# Maintenance
{ config, lib, ... }:

lib.mkIf config.dotfiles.features.autoUpgrade {
  system.autoUpgrade = {
    enable = true;
    flake = "/etc/nixos";
    operation = "boot";
    dates = "Sun 04:10";
    persistent = true;
    randomizedDelaySec = "45min";
    allowReboot = false;
    flags = [ "--print-build-logs" ];
  };

  systemd.services.nixos-upgrade.preStart = ''
    ${lib.getExe config.nix.package} flake update --flake /etc/nixos
  '';
}
