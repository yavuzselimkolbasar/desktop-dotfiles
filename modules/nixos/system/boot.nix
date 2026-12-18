# Boot
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.boot;
in
{
  boot.loader = {
    efi.canTouchEfiVariables = true;
    timeout = lib.mkDefault 0;
    systemd-boot = {
      enable = lib.mkForce (!cfg.secureBoot);
      editor = false;
      configurationLimit = 10;
    };
  };

  boot.lanzaboote = lib.mkIf cfg.secureBoot {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
    configurationLimit = 10;
    autoGenerateKeys.enable = true;
    autoEnrollKeys = {
      enable = true;
      includeMicrosoftKeys = true;
    };
  };

  environment.systemPackages = lib.optional cfg.secureBoot pkgs.sbctl;

  boot.plymouth.enable = true;
  boot.consoleLogLevel = 3;
  boot.kernelParams = [
    "quiet"
    "splash"
    "udev.log_level=3"
    "systemd.show_status=auto"
  ];

  boot.tmp.cleanOnBoot = true;
}
