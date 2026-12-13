# ClamAV. Real-time: clamonacc scans files in the chosen home folders when they
# are opened, blocks infected ones and moves them to quarantine. Scheduled:
# a full scan once a week. Signatures update every 4 hours. Detections are
# reported by dots-alert-watch (alerts.nix).
{ config, lib, ... }:

let
  cfg = config.dotfiles.security.antivirus;
  user = config.dotfiles.user.name;
  home = "/home/${user}";
  quarantine = "/var/lib/clamav/quarantine";

  # Never scanned: snapshots (copies of /home), caches, installed games (the
  # rest of Steam's folder is: programs there get network in Game Mode).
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

  restartOnFailure = {
    # The first start can come before the signatures are downloaded.
    Restart = "on-failure";
    RestartSec = "2min";
  };
in
lib.mkIf cfg.enable {
  services.clamav = {
    updater = {
      enable = true;
      # Each update makes the scanner reload its 1 GB database: every 4 hours
      # is fresh enough without the hourly CPU and memory spikes.
      interval = "*-*-* 00/4:00:00";
    };

    daemon.enable = true;
    daemon.settings = {
      LogSyslog = true;
      ExtendedDetectionInfo = true;
      ExcludePath = excluded;
    }
    // lib.optionalAttrs cfg.realtime {
      OnAccessIncludePath = map (folder: "${home}/${folder}") cfg.realtimeFolders;
      OnAccessPrevention = true; # opening waits for the scan; infected files are denied
      OnAccessExtraScanning = true; # also catches files created or moved in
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

  # A missed weekly scan (computer off) runs at the next boot.
  systemd.timers.clamdscan.timerConfig.Persistent = true;

  # Scanning gives way to games and everything else.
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
  }
  # Real-time folders must exist before clamonacc starts watching them.
  // lib.listToAttrs (
    map (folder: {
      name = "${home}/${folder}";
      value.d = {
        inherit user; # existing folders keep their mode
        group = "users";
      };
    }) (lib.optionals cfg.realtime cfg.realtimeFolders)
  );
}
