{ lib, pkgs, hostConfig, ... }:

{
  boot.loader = {
    efi.canTouchEfiVariables = true;
    timeout = lib.mkDefault 0; # menu hidden; hold Space while booting to show it
    systemd-boot = {
      enable = lib.mkForce (!hostConfig.secureBoot);
      editor = false; # no editing kernel parameters at boot (root bypass)
      configurationLimit = 10;
    };
  };

  # ==================================================
  # SECURE BOOT (lanzaboote)
  # Keys are generated on first boot. If the firmware is in "Setup Mode" they
  # are enrolled automatically (Microsoft keys included, so Windows and GPU
  # option ROMs keep working) on the next reboot.
  # ==================================================
  boot.lanzaboote = lib.mkIf hostConfig.secureBoot {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
    configurationLimit = 10;
    autoGenerateKeys.enable = true;
    autoEnrollKeys = {
      enable = true;
      includeMicrosoftKeys = true;
    };
  };

  environment.systemPackages = lib.optionals hostConfig.secureBoot [ pkgs.sbctl ];

  # ==================================================
  # INITRD & SPLASH
  # ==================================================
  boot.initrd = {
    systemd.enable = true;
    verbose = false;
  };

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
