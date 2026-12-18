# GNOME system
{ lib, ... }:

let
  inherit (lib.hm.gvariant) mkUint32;
in
{
  dconf.settings = {
    # Power & session
    "org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type = "nothing";
    "org/gnome/desktop/session".idle-delay = mkUint32 900;

    # Privacy
    "org/gnome/desktop/privacy" = {
      disable-camera = true;
      recent-files-max-age = 30;
      remove-old-temp-files = true;
      remove-old-trash-files = true;
    };

    # Night light & breaks
    "org/gnome/settings-daemon/plugins/color" = {
      night-light-enabled = true;
      night-light-schedule-automatic = false;
    };
    "org/gnome/desktop/break-reminders/eyesight".play-sound = true;
    "org/gnome/desktop/break-reminders/movement" = {
      duration-seconds = mkUint32 300;
      interval-seconds = mkUint32 1800;
      play-sound = true;
    };

    # Files
    "org/gnome/nautilus/preferences".default-folder-viewer = "icon-view";
    "org/gtk/gtk4/settings/file-chooser" = {
      view-type = "list";
      location-mode = "path-bar";
      show-hidden = false;
      sidebar-width = 140;
      sort-column = "name";
      sort-order = "ascending";
      sort-directories-first = true;
      date-format = "regular";
      type-format = "category";
    };
    "org/gtk/settings/file-chooser".clock-format = "12h";
  };
}
