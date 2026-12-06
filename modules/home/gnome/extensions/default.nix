# GNOME extensions: one list installs AND enables them (each package knows its
# own UUID), so the two can never drift apart. Settings are in the files below.
{ pkgs, ... }:

let
  extensions = with pkgs.gnomeExtensions; [
    dash-to-panel
    arc-menu
    user-themes
    gsconnect
    caffeine
    blur-my-shell
    tiling-shell
    appindicator
    just-perfection
    quick-settings-audio-panel
    clipboard-indicator
  ];
in
{
  imports = [
    ./dash-to-panel.nix
    ./arcmenu.nix
    ./tiling-shell.nix
    ./misc.nix
  ];

  home.packages = extensions;

  dconf.settings."org/gnome/shell" = {
    disable-user-extensions = false;
    enabled-extensions = map (e: e.extensionUuid) extensions;
    disabled-extensions = [ ];
  };
}
