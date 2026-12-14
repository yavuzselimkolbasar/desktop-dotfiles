# Start menu (opens with the Super key).
# Key names and types follow the installed ArcMenu's schema
# (schemas/org.gnome.shell.extensions.arcmenu.gschema.xml in its package):
# a key it doesn't know, or a value of the wrong type, is silently ignored.
{ lib, osConfig, ... }:

let
  inherit (lib.hm.gvariant) mkDictionaryEntry;

  # A list of string dicts (`aa{ss}`), the type ArcMenu uses for app lists.
  dicts = map (d: lib.mapAttrsToList (k: v: mkDictionaryEntry [ k v ]) d);

  # The pinned grid, in this order.
  pinnedApps = [
    { id = "org.gnome.Nautilus.desktop"; }
    {
      id = "gnome-extensions prefs arcmenu@arcmenu.com";
      name = "ArcMenu Settings";
      icon = "ArcMenu_ArcMenuIcon";
    }
    { id = "brave-origin.desktop"; }
    { id = "io.github.kolunmi.Bazaar.desktop"; }
    { id = "com.bitwarden.desktop.desktop"; }
    { id = "page.kramo.Cartridges.desktop"; }
    { id = "com.github.wwmm.easyeffects.desktop"; }
    { id = "io.ente.auth.desktop"; }
    { id = "filezilla.desktop"; }
    { id = "com.github.tchx84.Flatseal.desktop"; }
    { id = "io.missioncenter.MissionCenter.desktop"; }
    { id = "com.obsproject.Studio.desktop"; }
    { id = "org.gnome.Settings.desktop"; }
    { id = "org.vinegarhq.Sober.desktop"; }
    { id = "steam.desktop"; }
    { id = "com.termius.Termius.desktop"; }
  ];

  # Buttons in the bottom bar, next to power. Game Mode lives only here (its
  # app entry is hidden, see modules/nixos/gaming).
  extraButtons = [
    { id = "org.gnome.Nautilus.desktop"; }
    { id = "org.gnome.Ptyxis.desktop"; }
    { id = "org.gnome.Settings.desktop"; }
  ]
  ++ lib.optional osConfig.dotfiles.features.gaming {
    id = "steam-game-mode.desktop";
    name = "Game Mode";
    icon = "input-gaming-symbolic";
  };
in
{
  dconf.settings."org/gnome/shell/extensions/arcmenu" = {
    menu-layout = "az";
    pinned-apps = dicts pinnedApps;
    az-layout-extra-shortcuts = dicts extraButtons;

    # The button on the taskbar
    position-in-panel = "Left";
    menu-button-icon = "nix-snowflake-white";
    menu-button-icon-size = 37;
    menu-button-padding = 4;

    # Size and place: the width follows the taskbar (our menu-fit extension
    # sets menu-width-adjustment live), so it isn't set here.
    force-menu-location = "BottomCentered";
    menu-position-alignment = 0;
    menu-height = 550;
    left-panel-width = 290;
    right-panel-width = 205;

    # Hotkey: Super opens the menu on the primary monitor
    arcmenu-hotkey = [ "Super_L" ];
    arcmenu-hotkey-overlay-key-enabled = true;
    hotkey-open-primary-monitor = true;
    multi-monitor = false;

    # Behaviour
    menu-button-middle-click-action = "None";
    menu-button-right-click-action = "ContextMenu";
    show-activities-button = false;
    show-category-sub-menus = false;
    eleven-show-frequent-apps = false;
    dash-to-panel-standalone = false;

    # No "ArcMenu vXX released" popup. (Pinning the last-seen version here
    # instead made it pop up again on every boot after an update.)
    update-notifier-enabled = false;
  };
}
