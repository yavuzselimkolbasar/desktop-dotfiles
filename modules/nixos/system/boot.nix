{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles.boot;
in
{
  boot.loader = {
    efi.canTouchEfiVariables = true;
    timeout = lib.mkDefault 0; # menu hidden; hold Space while booting to show it
    systemd-boot = {
      enable = lib.mkForce (!cfg.secureBoot);
      editor = false; # no editing kernel parameters at boot (root bypass)
      configurationLimit = 10;
    };
  };

  # Secure Boot: keys are generated on first boot and enrolled on the next
  # boot if the firmware is in Setup Mode. Microsoft keys are included so
  # Windows and GPU option ROMs keep working.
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

  # systemd in the initrd: a faster, parallel early boot, and what TPM
  # unlocking with systemd-cryptenroll needs (README).
  boot.initrd.systemd.enable = true;

  # Quiet graphical boot; the LUKS passphrase prompt appears on the splash.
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
