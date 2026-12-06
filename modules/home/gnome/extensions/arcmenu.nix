# Start menu (opens with the Super key).
{ lib, pkgs, ... }:

let
  pinnedApps = [
    "org.gnome.Nautilus.desktop"
    "org.gnome.Console.desktop"
    "com.github.tchx84.Flatseal.desktop"
    "termius-app.desktop"
    "com.vscodium.codium.desktop"
    "io.ente.auth.desktop"
    "com.bitwarden.desktop.desktop"
    "com.brave.Browser.desktop"
    "com.discordapp.Discord.desktop"
    "steam.desktop"
    "page.kramo.Cartridges.desktop"
    "io.github.kolunmi.Bazaar.desktop"
    "com.obsproject.Studio.desktop"
  ];

  # pinned-apps is an `aa{sv}` value, which Home Manager's dconf module cannot
  # express, so it is written with `dconf write` at login instead.
  pinnedAppsGVariant = "[${lib.concatMapStringsSep ", " (id: "{'id': <'${id}'>}") pinnedApps}]";
in
{
  systemd.user.services.arcmenu-pinned-apps = {
    Unit = {
      Description = "Set ArcMenu pinned apps";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStartPre = "${pkgs.coreutils}/bin/sleep 5"; # let the extension load first
      ExecStart = "${lib.getExe pkgs.dconf} write /org/gnome/shell/extensions/arcmenu/pinned-apps \"${pinnedAppsGVariant}\"";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  dconf.settings."org/gnome/shell/extensions/arcmenu" = {
    menu-layout = "AZ";
    force-menu-location = "BottomCentered";
    position-in-panel = "Left";
    menu-button-icon = "Distro_Icon";
    distro-icon = 22;
    custom-menu-button-icon-size = 35.0;
    menu-height = 550;
    left-panel-width = 290;
    right-panel-width = 205;
    menu-width-adjustment = 75;
    menu-position-alignment = 0;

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
    eleven-disable-frequent-apps = true;
    dash-to-panel-standalone = false;

    # Icon sizes
    menu-item-icon-size = "Medium";
    menu-item-grid-icon-size = "Medium";
    menu-item-category-icon-size = "Medium";
    quicklinks-item-icon-size = "Medium";
    misc-item-icon-size = "Default";

    update-notifier-project-version = 69;
  };
}
