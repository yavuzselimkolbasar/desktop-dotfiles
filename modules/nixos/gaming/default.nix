{ config, lib, pkgs, ... }:

lib.mkIf config.dotfiles.features.gaming {
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = true;
  };

  programs.gamescope.enable = true;

  programs.gamemode = {
    enable = true;
    settings.general = {
      renice = 10;
      ioprio = 0;
      inhibit_screensaver = 1;
      softrealtime = "auto";
    };
  };

  users.users.${config.dotfiles.user.name}.extraGroups = [ "gamemode" ];
}
