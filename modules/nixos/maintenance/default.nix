# Weekly: take the configuration from GitHub (tools/default.nix), update flake inputs, build, and make the result the default for the
# NEXT boot. Never reboots or shuts down by itself. Old generations are
# cleaned by nh (system/nix.nix).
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
