# Every keyboard shortcut in one place.
# `none` disables a GNOME default; custom shortcuts are a plain list below and
# their dconf paths (custom0, custom1, ...) are generated.
{ lib, osConfig, ... }:

let
  inherit (lib.hm.gvariant) mkEmptyArray type;
  none = mkEmptyArray type.string;

  custom = [
    {
      name = "Terminal";
      binding = "<Super>t";
      command = "ptyxis --new-window";
    }
    {
      name = "File Manager";
      binding = "<Super>e";
      command = "nautilus";
    }
  ]
  ++ lib.optional osConfig.dotfiles.boot.windows {
    name = "Reboot to Windows";
    binding = "<Control><Alt>w";
    command = "dots windows";
  };

  customPath = i: "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom${toString i}/";

  customSettings = lib.listToAttrs (
    lib.imap0 (i: shortcut: {
      name = lib.removePrefix "/" (lib.removeSuffix "/" (customPath i));
      value = shortcut;
    }) custom
  );

  workspaces = lib.range 1 4;
  perWorkspace =
    prefix: binding:
    lib.listToAttrs (
      map (n: {
        name = "${prefix}-${toString n}";
        value = [ "${binding}${toString n}" ];
      }) workspaces
    );
in
{
  dconf.settings = {
    "org/gnome/desktop/wm/keybindings" = {
      close = [ "<Super>q" ];

      switch-windows = [ "<Alt>Tab" ];
      switch-windows-backward = [ "<Shift><Alt>Tab" ];
      cycle-windows = [ "<Super>Tab" ];
      cycle-windows-backward = [ "<Shift><Super>Tab" ];
      switch-group = [ "<Control><Alt>Tab" ];
      switch-group-backward = [ "<Shift><Control><Alt>Tab" ];
      cycle-group = [ "<Control><Super>Tab" ];
      cycle-group-backward = [ "<Shift><Control><Super>Tab" ];

      switch-input-source = [ "<Super>space" ];
      switch-input-source-backward = [ "<Shift><Super>space" ];

      # Disabled defaults
      maximize = none;
      unmaximize = none;
      minimize = none;
      switch-applications = none;
      switch-applications-backward = none;
      switch-panels = none;
      switch-panels-backward = none;
      cycle-panels = none;
      cycle-panels-backward = none;
      panel-run-dialog = none;
      move-to-monitor-up = none;
      move-to-monitor-down = none;
      move-to-monitor-left = none;
      move-to-monitor-right = none;
      move-to-workspace-left = none;
      move-to-workspace-right = none;
      move-to-workspace-last = none;
      switch-to-workspace-left = none;
      switch-to-workspace-right = none;
      switch-to-workspace-last = none;
    }
    // perWorkspace "switch-to-workspace" "<Super>"
    // perWorkspace "move-to-workspace" "<Shift><Super>";

    "org/gnome/mutter/keybindings" = {
      toggle-tiled-left = none;
      toggle-tiled-right = none;
    };

    "org/gnome/mutter/wayland/keybindings".restore-shortcuts = none;

    "org/gnome/shell/keybindings" = {
      screenshot = [ "Print" ];
      show-screenshot-ui = [ "<Shift><Super>s" ];
      show-screen-recording-ui = [ "<Super>r" ];

      focus-active-notification = none;
      toggle-application-view = none;
      toggle-message-tray = none;
      toggle-quick-settings = none;
      switch-to-application-1 = none;
      switch-to-application-2 = none;
      switch-to-application-3 = none;
      switch-to-application-4 = none;
    };

    "org/gnome/settings-daemon/plugins/media-keys" = {
      custom-keybindings = lib.imap0 (i: _: customPath i) custom;

      play = [ "AudioPlay" ];
      next = [ "AudioNext" ];
      previous = [ "AudioPrev" ];
      mic-mute = [ "<Super>AudioMute" ];
      search = [ "<Alt>q" ];
      www = [ "<Super>b" ];

      help = none;
      logout = none;
      shutdown = none;
      screenreader = none;
      magnifier = none;
      magnifier-zoom-in = none;
      magnifier-zoom-out = none;
    };
  }
  // customSettings;
}
