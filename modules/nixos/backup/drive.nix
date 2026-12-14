# Daily encrypted backups with restic to a folder on a second internal drive
# (dotfiles.backup.drive). The same folders and retention as the offline
# backup (offline.nix) and the same repository password.
#
# Unlike the offline drive this one stays connected, so ransomware or a
# Windows problem could reach it: it is the always-current copy, protecting
# against a dead SSD or a broken install. The offline USB backup is the copy
# nothing can reach.
{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles.backup.drive;
  alert = lib.getExe config.dotfiles.internal.alert;

  device = "/dev/disk/by-uuid/${cfg.uuid}";
  mountpoint = "/run/dots-backup-drive";
  state = "/var/lib/dots-backup"; # shared with offline.nix: same password
in
lib.mkIf (cfg.uuid != null) {
  services.restic.backups.drive = {
    repository = "${mountpoint}/${cfg.folder}";
    passwordFile = "${state}/password";
    initialize = true;
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true; # missed while the PC was off: runs at the next start
      RandomizedDelaySec = "1h";
    };
    inhibitsSleep = true;
    createWrapper = true; # `sudo restic-drive snapshots`

    paths = [
      "/home"
      "/etc/nixos"
    ]
    ++ lib.optional config.dotfiles.boot.secureBoot "/var/lib/sbctl" # Secure Boot keys
    ++ config.dotfiles.backup.offline.extraPaths;
    exclude = [
      "/home/*/.cache"
      "/home/*/.local/share/Trash"
      "/home/*/.var/app/*/cache"
      "/home/*/.steam"
    ];
    extraBackupArgs = [
      "--one-file-system" # skips nested subvolumes: snapshots, Steam, x86sim, containers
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
    # The drive is mounted in the prepare step; a private /tmp would give each
    # step its own mounts, and the backup step would see an empty folder.
    serviceConfig.PrivateTmp = lib.mkForce false;
  };
}
