# Security: antivirus
{ config, lib, ... }:

let
  cfg = config.dotfiles.security.antivirus;
  user = config.dotfiles.user.name;
  home = "/home/${user}";
  quarantine = "/var/lib/clamav/quarantine";

  excluded = [
    "^/proc/"
    "^/sys/"
    "^/nix/store/"
    "^/\\.snapshots/"
    "^/home/\\.snapshots/"
    "^/home/[^/]+/\\.cache/"
    "^/home/[^/]+/\\.local/share/Steam/steamapps/"
    "^/home/[^/]+/\\.local/share/flatpak/"
    "^/home/[^/]+/\\.local/share/containers/"
    "^/home/[^/]+/\\.local/share/x86sim-sandbox/"
  ];

  onAccessSkipped = [
    ".cache"
    ".local/share/Steam/steamapps"
    ".local/share/flatpak"
    ".local/share/containers"
    ".local/share/x86sim-sandbox"
    ".cargo/registry"
    ".rustup"
    ".npm"
  ];

  restartOnFailure = {
    Restart = "on-failure";
    RestartSec = "2min";
  };
in
lib.mkIf cfg.enable {
  services.clamav = {
    updater = {
      enable = true;
      interval = "*-*-* 00/4:00:00";
    };

    daemon.enable = true;
    daemon.settings = {
      LogSyslog = true;
      ExtendedDetectionInfo = true;
      ExcludePath = excluded;
    }
    // lib.optionalAttrs cfg.realtime {
      OnAccessIncludePath = home;
      OnAccessExcludePath = map (folder: "${home}/${folder}") (onAccessSkipped ++ cfg.realtimeExclude);
      OnAccessExcludeUname = "clamav";
      OnAccessPrevention = true;
      OnAccessExtraScanning = true;
      OnAccessMaxFileSize = "100M";
    };

    clamonacc.enable = cfg.realtime;

    scanner = {
      enable = true;
      interval = "Sun *-*-* 13:00:00";
    };
  };

  systemd.services.clamav-clamonacc.serviceConfig = lib.mkIf cfg.realtime (
    restartOnFailure
    // {
      ExecStart = lib.mkForce "${lib.getExe' config.services.clamav.package "clamonacc"} -F --fdpass --move=${quarantine}";
    }
  );
  systemd.services.clamav-daemon.serviceConfig = restartOnFailure;
  systemd.services.clamav-daemon.unitConfig.StartLimitIntervalSec = 0;
  systemd.services.clamav-clamonacc.unitConfig = lib.mkIf cfg.realtime { StartLimitIntervalSec = 0; };
  systemd.services.clamav-freshclam.serviceConfig = restartOnFailure;

  systemd.timers.clamdscan.timerConfig.Persistent = true;

  systemd.slices.system-clamav.sliceConfig = {
    CPUWeight = 20;
    IOWeight = 20;
  };

  systemd.tmpfiles.settings.clamav = {
    ${quarantine}.d = {
      mode = "0700";
      user = "root";
      group = "root";
    };
  };

  boot.kernel.sysctl."fs.inotify.max_user_watches" = lib.mkIf cfg.realtime (
    lib.mkOverride 900 1048576
  );
}
