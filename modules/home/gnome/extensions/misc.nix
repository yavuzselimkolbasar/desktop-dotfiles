# Small extensions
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
      static-blur = true;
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
      excluded-apps = [ "Bitwarden" ];
    };

    "org/gnome/shell/extensions/gsconnect" = {
      name = osConfig.networking.hostName;
      missing-openssl = false;
    };

    "org/gnome/shell/extensions/just-perfection" = {
      support-notifier-type = 0;
      startup-status = 0;
    };

    "org/gnome/shell/extensions/quick-settings-audio-panel".version = 2;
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
