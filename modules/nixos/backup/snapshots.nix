# Backup: snapshots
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

  systemd.tmpfiles.settings.snapshots = {
    "/.snapshots".v.mode = "0750";
    "/home/.snapshots".v.mode = "0750";
    "${home}/.local".d = owned;
    "${home}/.local/share".d = owned;
    "${home}/.cache".v = owned // {
      mode = "0700";
    };
    "${home}/.local/share/flatpak".v = owned;
  }
  // lib.optionalAttrs config.dotfiles.features.gaming {
    "${home}/.local/share/Steam".v = owned;
  };
}
