# Steam
{
  lib,
  osConfig,
  pkgs,
  ...
}:

lib.mkIf osConfig.dotfiles.features.gaming {
  xdg.autostart = {
    enable = true;
    entries = [
      "${
        pkgs.makeDesktopItem {
          name = "steam-silent";
          desktopName = "Steam (tray)";
          icon = "steam";
          exec = "steam -silent";
          noDisplay = true;
        }
      }/share/applications/steam-silent.desktop"
    ];
  };
}
