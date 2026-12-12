# Windows-style taskbar at the bottom.
{ lib, ... }:

let
  # Settings are looked up by the monitor's EDID id, then by its index. The ids
  # cover the original desktop; the indexes cover every other screen (VMs, TVs,
  # new monitors), which would otherwise get the extension's defaults.
  monitors = [
    "GSM-309NTWG6J321"
    "LEN-URHK8GKL"
    "0"
    "1"
    "2"
  ];

  layout = [
    {
      element = "showAppsButton";
      visible = false;
      position = "centered";
    }
    {
      element = "activitiesButton";
      visible = false;
      position = "centered";
    }
    {
      element = "leftBox";
      visible = true;
      position = "centerMonitor";
    }
    {
      element = "taskbar";
      visible = true;
      position = "centerMonitor";
    }
    {
      element = "centerBox";
      visible = true;
      position = "centerMonitor";
    }
    {
      element = "rightBox";
      visible = true;
      position = "stackedBR";
    }
    {
      element = "dateMenu";
      visible = true;
      position = "stackedBR";
    }
    {
      element = "systemMenu";
      visible = true;
      position = "stackedBR";
    }
    {
      element = "desktopButton";
      visible = false;
      position = "stackedBR";
    }
  ];

  perMonitor = value: builtins.toJSON (lib.genAttrs monitors (_: value));
in
{
  dconf.settings."org/gnome/shell/extensions/dash-to-panel" = {
    panel-positions = perMonitor "BOTTOM";
    panel-anchors = perMonitor "MIDDLE";
    panel-element-positions = perMonitor layout;
    panel-side-margins = 0;
    multi-monitors = false;

    # Icons
    appicon-margin = 4;
    appicon-padding = 3;
    animate-appicon-hover = true;
    animate-appicon-hover-animation-type = "SIMPLE";
    dot-position = "BOTTOM";
    dot-style-focused = "DASHES";
    dot-style-unfocused = "SQUARES";
    progress-show-count = true;
    show-favorites = true;
    show-apps-icon-file = "";
    show-apps-override-escape = false;
    secondarymenu-contains-showdetails = true;
    hotkeys-overlay-combo = "TEMPORARILY";

    # Scrolling
    scroll-icon-action = "NOTHING";
    scroll-panel-action = "NOTHING";

    # Window previews
    show-window-previews-timeout = 150;
    window-preview-animation-time = 100;
    window-preview-title-position = "TOP";

    # Transparency
    trans-use-custom-opacity = true;
    trans-panel-opacity = 0.3;
    trans-use-dynamic-opacity = true;
    trans-dynamic-behavior = "FOCUSED_WINDOWS";
    trans-dynamic-anim-target = 0.5;
  };
}
