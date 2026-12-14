# Small extensions with only a few settings each.
{ lib, osConfig, ... }:

let
  inherit (lib.hm.gvariant) mkDictionaryEntry mkTuple;
in

{
  dconf.settings = {
    "org/gnome/shell/extensions/blur-my-shell".settings-version = 2;
    "org/gnome/shell/extensions/blur-my-shell/panel" = {
      brightness = 0.6;
      sigma = 30;
      static-blur = true; # blurs the wallpaper once instead of every frame
      override-background-dynamically = true;
      pipeline = "pipeline_default";
    };
    "org/gnome/shell/extensions/blur-my-shell/appfolder" = {
      brightness = 0.6;
      sigma = 30;
    };

    "org/gnome/shell/extensions/caffeine" = {
      show-indicator = "never";
      show-notifications = false;
      cli-toggle = false;
      indicator-position-max = 1;
    };

    "org/gnome/shell/extensions/clipboard-indicator" = {
      toggle-menu = [ "<Super>v" ];
      excluded-apps = [ "Bitwarden" ]; # never record copied passwords
    };

    "org/gnome/shell/extensions/gsconnect" = {
      name = osConfig.networking.hostName;
      missing-openssl = false;
    };

    "org/gnome/shell/extensions/just-perfection" = {
      support-notifier-type = 0;
      # Log in to the desktop, not the Activities overview GNOME opens by default.
      startup-status = 0;
    };

    "org/gnome/shell/extensions/quick-settings-audio-panel".version = 2;
    # Audio panel placement in Quick Settings, in the format the extension
    # writes now (panel name -> column, row, position).
    "org/gnome/shell/extensions/libpanel".layout = [
      (mkDictionaryEntry [
        "quick-settings-audio-panel@rayzeq.github.io/main"
        (mkTuple [
          "primary"
          0
          0
        ])
      ])
    ];
  };
}
