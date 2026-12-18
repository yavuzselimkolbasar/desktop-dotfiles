# Backup: drive
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.backup.drive;
  alert = lib.getExe config.dotfiles.internal.alert;

  device = "/dev/disk/by-uuid/${cfg.uuid}";
  mountpoint = "/run/dots-backup-drive";
  state = "/var/lib/dots-backup";
in
lib.mkIf (cfg.uuid != null) {
  services.restic.backups.drive = {
    repository = "${mountpoint}/${cfg.folder}";
    passwordFile = "${state}/password";
    initialize = true;
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
    inhibitsSleep = true;
    createWrapper = true;

    paths = [
      "/home"
      "/etc/nixos"
    ]
    ++ lib.optional config.dotfiles.boot.secureBoot "/var/lib/sbctl"
    ++ config.dotfiles.backup.offline.extraPaths;
    exclude = [
      "/home/*/.cache"
      "/home/*/.local/share/Trash"
      "/home/*/.var/app/*/cache"
      "/home/*/.steam"
    ];
    extraBackupArgs = [
      "--one-file-system"
      "--exclude-caches"
    ];
    pruneOpts = [
      "--keep-daily 7"
      "--keep-weekly 8"
      "--keep-monthly 12"
    ];
    runCheck = true;

    backupPrepareCommand = ''
      set -eu
      install -d -m 0700 ${state}
      if [ ! -s ${state}/password ]; then
        (umask 077; ${lib.getExe pkgs.openssl} rand -base64 32 > ${state}/password)
        ${alert} critical "Backup password created" "Run 'sudo dots backup password' and store it in your password manager. Without it the backups can't be restored."
      fi
      install -d -m 0700 ${mountpoint}
      if ! mountpoint -q ${mountpoint}; then
        # Already open in Files: use that mount (findmnt escapes spaces as
        # \x20, printf %b turns them back). Otherwise mount it for the backup.
        current=$(findmnt -nr -o TARGET -S UUID=${cfg.uuid} | head -n 1)
        if [ -n "$current" ]; then
          mount --bind "$(printf '%b' "$current")" ${mountpoint}
        else
          mount -o nosuid,nodev,noexec ${device} ${mountpoint}
        fi
      fi
    '';

    backupCleanupCommand = ''
      sync
      umount ${mountpoint} || true
      if [ "''${SERVICE_RESULT:-}" = success ]; then
        date --iso-8601=seconds > ${state}/last-success-drive
      else
        ${alert} critical "Backup failed" "The daily backup to the ${cfg.folder} folder didn't finish. See: journalctl -u restic-backups-drive"
      fi
    '';
  };

  systemd.services.restic-backups-drive = {
    path = [ pkgs.util-linux ];
    serviceConfig.PrivateTmp = lib.mkForce false;
  };
}
