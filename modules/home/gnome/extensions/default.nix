# GNOME extensions
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  placementRules = osConfig.dotfiles.desktop.windowPlacement;
  window-placement = import ./window-placement {
    inherit lib pkgs;
    rules = placementRules;
  };

  menu-fit = import ./menu-fit { inherit lib pkgs; };

  mullvad-toggle = import ./mullvad-toggle {
    inherit lib pkgs;
    mullvad = osConfig.services.mullvad-vpn.package;
  };

  arcmenu =
    let
      shell = lib.versions.major pkgs.gnome-shell.version;
      entry = lib.findFirst (e: e.uuid == "arcmenu@arcmenu.com") null (
        lib.importJSON "${pkgs.path}/pkgs/desktops/gnome/extensions/extensions.json"
      );
      release = entry.shell_version_map.${shell};
      gmenuImport = "import GMenu from 'gi://GMenu';";
      gmenuFixed = "import GIRepository from 'gi://GIRepository'; GIRepository.Repository.dup_default().prepend_search_path('${pkgs.gnome-menus}/lib/girepository-1.0'); const {default: GMenu} = await import('gi://GMenu');";
    in
    (pkgs.gnomeExtensions.buildShellExtension {
      inherit (entry)
        uuid
        name
        pname
        description
        link
        ;
      inherit (release) version sha256 metadata;
    }).overrideAttrs
      (old: {
        postPatch = (old.postPatch or "") + ''
          { grep -rlF "${gmenuImport}" . || true; } | while read -r f; do
            substituteInPlace "$f" --replace-fail "${gmenuImport}" "${gmenuFixed}"
          done
        '';
      });

  extensions =
    with pkgs.gnomeExtensions;
    [
      dash-to-panel
      arcmenu
      user-themes
      gsconnect
      caffeine
      blur-my-shell
      tiling-shell
      appindicator
      just-perfection
      quick-settings-audio-panel
      clipboard-indicator
      menu-fit
    ]
    ++ [ window-placement ]
    ++ lib.optional osConfig.dotfiles.network.mullvad mullvad-toggle;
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
