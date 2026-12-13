{ config, lib, pkgs, ... }:

let
  # Picks the session GDM starts at the next login, then ends this one.
  # AccountsService remembers it per user; failures just leave it unchanged.
  switchTo =
    session: quit:
    pkgs.writeShellScript "switch-to-${session}" ''
      ${pkgs.systemd}/bin/busctl call org.freedesktop.Accounts \
        /org/freedesktop/Accounts/User$(${pkgs.coreutils}/bin/id -u) \
        org.freedesktop.Accounts.User SetSession s ${session} || true
      ${quit}
    '';

  # Steam's "Switch to Desktop" button runs steamos-session-select.
  steamos-session-select = pkgs.writeShellScriptBin "steamos-session-select" ''
    exec ${switchTo "gnome" "steam -shutdown"}
  '';

  # App grid entry on the desktop: log out into Game Mode.
  gameModeLauncher = pkgs.makeDesktopItem {
    name = "steam-game-mode";
    desktopName = "Game Mode";
    comment = "Switch to the Steam Deck interface (logs out of the desktop)";
    icon = "steam";
    exec = toString (switchTo "steam" "${pkgs.gnome-session}/bin/gnome-session-quit --logout --no-prompt");
    categories = [ "Game" ];
  };
in
lib.mkIf config.dotfiles.features.gaming {
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = true;

    # Game Mode: the Steam Deck interface as its own session. Pick "Steam"
    # with the gear on the login screen, or open "Game Mode" from the app grid;
    # Steam's "Switch to Desktop" comes back to GNOME.
    gamescopeSession = {
      enable = true;
      args = [ "--adaptive-sync" ];
    };
    extraPackages = [ steamos-session-select ];
  };

  environment.systemPackages = [ gameModeLauncher ];

  programs.gamescope.enable = true;

  # Launchers shipped as AppImages (Epic's own Linux launcher, ...) open with a click.
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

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
