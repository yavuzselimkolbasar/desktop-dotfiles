# ClamAV. Real-time: clamonacc scans files anywhere in the home folder when
# they are opened, blocks infected ones and moves them to quarantine. Scheduled:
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

  # The same, for real-time protection, relative to the home folder.
  onAccessSkipped = [
    ".cache"
    ".local/share/Steam/steamapps"
    ".local/share/flatpak"
    ".local/share/containers"
    ".local/share/x86sim-sandbox"
    # Downloaded toolchains and package caches: rewritten often, very many files.
    ".cargo/registry"
    ".rustup"
    ".npm"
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
      OnAccessIncludePath = home;
      # Plain folder paths here (no patterns): machine-managed data that is
      # opened constantly or is huge, where scanning would only slow things down.
      OnAccessExcludePath = map (folder: "${home}/${folder}") (onAccessSkipped ++ cfg.realtimeExclude);
      OnAccessExcludeUname = "clamav"; # the scanner opening files itself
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
  };

  # Watching the whole home folder needs one inotify watch per folder; the
  # usual limit (524288, a NixOS default) can run out with big projects or
  # game libraries. Above that default, below anything a host sets itself.
  boot.kernel.sysctl."fs.inotify.max_user_watches" = lib.mkIf cfg.realtime (lib.mkOverride 900 1048576);
}
