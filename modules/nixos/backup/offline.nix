# Offline, encrypted backups with restic (the upstream services.restic module).
#
# Plug in a drive labelled DOTS-BACKUP (make one with `dots backup prepare`)
# and the backup starts by itself: mount, back up, prune, check, unmount,
# notify. The drive is hidden from the desktop and never mounted otherwise, so
# ransomware can only reach it during those few minutes. Unplug it afterwards.
#
# The repository password is created on the first backup in
# /var/lib/dots-backup/password. Save it somewhere else too (`sudo dots backup
# password`): without it the backups can't be read.
{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles.backup.offline;
  alert = lib.getExe config.dotfiles.internal.alert;

  label = "DOTS-BACKUP";
  device = "/dev/disk/by-label/${label}";
  deviceUnit = "dev-disk-by\\x2dlabel-DOTS\\x2dBACKUP.device";
  mountpoint = "/run/dots-backup";
  state = "/var/lib/dots-backup";
in
lib.mkIf cfg.enable {
  services.restic.backups.offline = {
    repository = "${mountpoint}/restic";
    passwordFile = "${state}/password";
    initialize = true;
    timerConfig = null; # started by plugging in the drive (udev rule below)
    inhibitsSleep = true;
    createWrapper = true; # `sudo restic-offline snapshots`, after `sudo dots backup open`

    paths = [
      "/home"
      "/etc/nixos"
    ]
    ++ lib.optional config.dotfiles.boot.secureBoot "/var/lib/sbctl" # Secure Boot keys
    ++ cfg.extraPaths;
    # Nested subvolumes (snapshots, caches, Steam, Flatpak) are skipped by
    # --one-file-system; these cover the rest.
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
      mountpoint -q ${mountpoint} || mount -o nosuid,nodev,noexec ${device} ${mountpoint}
      ${alert} normal "Backup started" "Keep the backup drive plugged in until it finishes."
    '';

    backupCleanupCommand = ''
      sync
      umount ${mountpoint} || true
      if [ "''${SERVICE_RESULT:-}" = success ]; then
        date --iso-8601=seconds > ${state}/last-success
        ${alert} normal "Backup finished" "You can unplug the backup drive now."
      else
        ${alert} critical "Backup failed" "See: journalctl -u restic-backups-offline"
      fi
    '';
  };

  systemd.services.restic-backups-offline = {
    path = [ pkgs.util-linux ];
    # The drive is mounted in the prepare step; a private /tmp would give each
    # step its own mounts, and the backup step would see an empty folder.
    serviceConfig.PrivateTmp = lib.mkForce false;
    unitConfig.ConditionPathExists = device;
    bindsTo = [ deviceUnit ]; # unplugging stops the backup
    after = [ deviceUnit ];
  };

  # Start the backup when the drive appears, and keep GNOME from mounting it.
  services.udev.extraRules = ''
    SUBSYSTEM=="block", ENV{ID_FS_LABEL}=="${label}", ENV{UDISKS_IGNORE}="1"
    ACTION=="add", SUBSYSTEM=="block", ENV{ID_FS_LABEL}=="${label}", TAG+="systemd", ENV{SYSTEMD_WANTS}+="restic-backups-offline.service"
  '';

  # A nudge when the last backup is more than a week old.
  systemd.services.dots-backup-reminder = {
    description = "Remind to plug in the backup drive";
    serviceConfig.Type = "oneshot";
    script = ''
      last=$(stat -c %Y ${state}/last-success 2>/dev/null || echo 0)
      if [ $(( $(date +%s) - last )) -gt $(( 7 * 86400 )) ]; then
        ${alert} normal "Time for a backup" "Plug in the DOTS-BACKUP drive; the backup starts by itself."
      fi
    '';
  };
  systemd.timers.dots-backup-reminder = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Sat 12:00";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };
}
