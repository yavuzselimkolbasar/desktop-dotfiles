# Read-only btrfs snapshots with snapper. Your user can browse
# /home/.snapshots/<n>/snapshot to get old versions back, but cannot change or
# delete them, so ransomware running as your user cannot either.
#
# Big, replaceable data lives in its own subvolumes, which snapshots skip:
# caches, Steam games and Flatpak runtimes (the offline backup skips them too).
{ config, lib, ... }:

let
  user = config.dotfiles.user.name;
  home = "/home/${user}";

  owned = {
    inherit user;
    group = "users";
  };
in
lib.mkIf config.dotfiles.backup.snapshots {
  services.snapper = {
    snapshotInterval = "hourly";
    persistentTimer = true;
    configs = {
      home = {
        SUBVOLUME = "/home";
        ALLOW_USERS = [ user ];
        SYNC_ACL = true;
        TIMELINE_CREATE = true;
        TIMELINE_CLEANUP = true;
        TIMELINE_LIMIT_HOURLY = 12;
        TIMELINE_LIMIT_DAILY = 7;
        TIMELINE_LIMIT_WEEKLY = 4;
        TIMELINE_LIMIT_MONTHLY = 6;
        TIMELINE_LIMIT_QUARTERLY = 0;
        TIMELINE_LIMIT_YEARLY = 0;
      };
      # The system itself is rebuilt from /etc/nixos; this keeps /var/lib and /etc.
      root = {
        SUBVOLUME = "/";
        TIMELINE_CREATE = true;
        TIMELINE_CLEANUP = true;
        TIMELINE_LIMIT_HOURLY = 0;
        TIMELINE_LIMIT_DAILY = 7;
        TIMELINE_LIMIT_WEEKLY = 2;
        TIMELINE_LIMIT_MONTHLY = 0;
        TIMELINE_LIMIT_QUARTERLY = 0;
        TIMELINE_LIMIT_YEARLY = 0;
      };
    };
  };

  # `v` creates a btrfs subvolume when the path doesn't exist yet (a plain
  # folder on other filesystems) and leaves existing folders alone.
  systemd.tmpfiles.settings.snapshots = {
    "/.snapshots".v.mode = "0750";
    "/home/.snapshots".v.mode = "0750";
    "${home}/.local".d = owned;
    "${home}/.local/share".d = owned;
    "${home}/.cache".v = owned // { mode = "0700"; };
    "${home}/.local/share/flatpak".v = owned;
  }
  // lib.optionalAttrs config.dotfiles.features.gaming {
    "${home}/.local/share/Steam".v = owned;
  };
}
