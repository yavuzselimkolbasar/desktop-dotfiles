# ArcMenu
{ lib, osConfig, ... }:

let
  inherit (lib.hm.gvariant) mkDictionaryEntry;

  dicts = map (
    d:
    lib.mapAttrsToList (
      k: v:
      mkDictionaryEntry [
        k
        v
      ]
    ) d
  );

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

    position-in-panel = "Left";
    menu-button-icon = "nix-snowflake-white";
    menu-button-icon-size = 37;
    menu-button-padding = 4;

    force-menu-location = "BottomCentered";
    menu-position-alignment = 0;
    menu-height = 550;
    left-panel-width = 290;
    right-panel-width = 205;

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

    update-notifier-enabled = false;
  };
}
