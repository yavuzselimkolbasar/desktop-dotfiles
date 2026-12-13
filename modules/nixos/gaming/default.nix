{ config, lib, pkgs, ... }:

let
  streaming = config.dotfiles.features.streaming;
  nvidia = config.dotfiles.hardware.gpu == "nvidia";
  privateV4 = "{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 }";
  privateV6 = "{ fe80::/10, fc00::/7 }";

  # Game Mode itself: what NixOS's gamescopeSession runs, plus Sunshine for
  # the length of the session only.
  gameModeSession = pkgs.writeShellScript "steam-game-mode" ''
    # Only one Steam can run. A desktop Steam (still open, or left over after
    # a logout) would take over this session's start command ("Steam is
    # already running") and Game Mode would close at once. Close it first, and
    # force it if it hangs.
    uid=$(${pkgs.coreutils}/bin/id -u)
    if ${pkgs.procps}/bin/pgrep -u "$uid" -x steam >/dev/null; then
      steam -shutdown || true
      for _ in $(${pkgs.coreutils}/bin/seq 20); do
        ${pkgs.procps}/bin/pgrep -u "$uid" -x steam >/dev/null || break
        ${pkgs.coreutils}/bin/sleep 0.5
      done
      ${pkgs.procps}/bin/pkill -KILL -u "$uid" -x steam || true
      ${pkgs.procps}/bin/pkill -KILL -u "$uid" -x steamwebhelper || true
    fi

    ${lib.optionalString streaming ''
      systemctl --user start sunshine.service
      trap 'systemctl --user stop sunshine.service' EXIT
    ''}
    gamescope --steam --adaptive-sync -- steam -tenfoot -pipewire-dmabuf
  '';
  gameModeSessionFile =
    (pkgs.writeTextDir "share/wayland-sessions/steam.desktop" ''
      [Desktop Entry]
      Name=Steam (Game Mode)
      Comment=The Steam Deck interface
      Exec=${gameModeSession}
      Type=Application
    '').overrideAttrs
      (_: {
        passthru.providedSessions = [ "steam" ];
      });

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

  # Steam's "Switch to Desktop" button runs steamos-session-select: Steam
  # closes, which ends Game Mode and shows the desktop again (or, when Game
  # Mode was picked on the login screen, makes the next login the desktop).
  steamos-session-select = pkgs.writeShellScriptBin "steamos-session-select" ''
    exec ${switchTo "gnome" "steam -shutdown"}
  '';

  # Game Mode from the desktop runs on its own screen (virtual terminal 8),
  # next to the desktop instead of replacing it: no logout, no login screen,
  # and the desktop with its open windows is still there when you come back.
  user = config.dotfiles.user.name;
  vt = "8";
  rememberDesktop = pkgs.writeShellScript "game-mode-remember" ''
    ${pkgs.coreutils}/bin/cat /sys/class/tty/tty0/active > /run/game-mode-return
  '';
  backToDesktop = pkgs.writeShellScript "game-mode-return" ''
    vt=$(${pkgs.coreutils}/bin/cat /run/game-mode-return 2>/dev/null || true)
    vt=''${vt#tty}
    if [[ $vt =~ ^[0-9]+$ ]] && [ "$vt" != ${vt} ]; then
      exec ${pkgs.kbd}/bin/chvt "$vt"
    fi
  '';

  # App grid entry on the desktop: start Game Mode, or bring it back to the
  # front if it is already running.
  enterGameMode = pkgs.writeShellScript "enter-game-mode" ''
    if ${pkgs.systemd}/bin/systemctl is-active --quiet game-mode.service; then
      for s in $(${pkgs.systemd}/bin/loginctl list-sessions --no-legend | ${pkgs.gawk}/bin/awk '{ print $1 }'); do
        if [ "$(${pkgs.systemd}/bin/loginctl show-session "$s" -p VTNr --value)" = ${vt} ]; then
          exec ${pkgs.systemd}/bin/loginctl activate "$s"
        fi
      done
    fi
    exec ${pkgs.systemd}/bin/systemctl start --no-block game-mode.service
  '';
  gameModeLauncher = pkgs.makeDesktopItem {
    name = "steam-game-mode";
    desktopName = "Game Mode";
    comment = "Switch to the Steam Deck interface; Steam's \"Switch to Desktop\" comes back";
    icon = "steam";
    exec = toString enterGameMode;
    categories = [ "Game" ];
  };
in
lib.mkIf config.dotfiles.features.gaming {
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = true;

    extraPackages = [ steamos-session-select ];
  };

  # Game Mode: the Steam Deck interface. Open "Game Mode" from the app grid;
  # Steam's "Switch to Desktop" closes it and shows the desktop again. It can
  # also be picked as a session with the gear on the login screen.
  services.displayManager.sessionPackages = [ gameModeSessionFile ];
  environment.systemPackages = [ gameModeLauncher ];

  # The Game Mode screen: a login session of its own on virtual terminal 8,
  # started without a password because you are already logged in on the
  # desktop (only you may start it, below).
  systemd.services.game-mode = {
    description = "Steam Game Mode";
    after = [
      "systemd-user-sessions.service"
      "systemd-logind.service"
    ];
    wants = [ "systemd-logind.service" ];
    conflicts = [ "getty@tty${vt}.service" ];
    restartIfChanged = false; # never pull you out of a game on an update
    environment = {
      XDG_SESSION_TYPE = "wayland";
      XDG_SESSION_CLASS = "user";
      XDG_SESSION_DESKTOP = "gamescope";
    };
    path = [
      "/run/wrappers"
      "/etc/profiles/per-user/${user}"
      "/run/current-system/sw"
    ];
    serviceConfig = {
      User = user;
      PAMName = "game-mode";
      TTYPath = "/dev/tty${vt}";
      TTYReset = true;
      TTYVHangup = true;
      TTYVTDisallocate = true;
      StandardInput = "tty";
      StandardOutput = "journal";
      StandardError = "journal";
      UtmpIdentifier = "%n";
      UtmpMode = "user";
      # As root ("+"): remember the desktop's screen and switch to this one
      # first, so the session is in front when gamescope takes the display.
      ExecStartPre = [
        "+${rememberDesktop}"
        "+${pkgs.kbd}/bin/chvt ${vt}"
      ];
      ExecStart = gameModeSession;
      ExecStopPost = "+${backToDesktop}";
    };
  };
  security.pam.services.game-mode.startSession = true;

  # Only the desktop user may start, stop or restart Game Mode, without a password.
  security.polkit.extraConfig = ''
    polkit.addRule(function (action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "game-mode.service" &&
          subject.user == "${user}") {
        return polkit.Result.YES;
      }
    });
  '';

  # Streaming to Moonlight or Artemis (Apollo's client) while in Game Mode:
  # Sunshine, the host Apollo is built on (Apollo itself is Windows-only).
  # Started and stopped by the session above, never on the desktop.
  services.sunshine = lib.mkIf streaming {
    enable = true;
    # NVENC on NVIDIA needs the CUDA build (compiled once per Sunshine update).
    package = if nvidia then pkgs.sunshine.override { cudaSupport = true; } else pkgs.sunshine;
    capSysAdmin = true; # screen capture straight from the GPU (KMS), which gamescope needs
    autoStart = false;
    openFirewall = false; # local network only, below
    settings = {
      sunshine_name = config.networking.hostName;
      capture = "kms";
      encoder = if nvidia then "nvenc" else "vaapi";
      origin_web_ui_allowed = "pc"; # settings page only from this computer
    };
  };
  # Not part of the desktop session: only Game Mode starts it.
  systemd.user.services.sunshine = lib.mkIf streaming {
    wantedBy = lib.mkForce [ ];
    wants = lib.mkForce [ ];
    partOf = lib.mkForce [ ];
    after = lib.mkForce [ ];
  };
  # Moonlight's ports, from home and private networks only (WireGuard
  # included) and Tailscale; the settings page (47990) stays closed to the network.
  networking.firewall.extraInputRules = lib.mkIf streaming (
    ''
    ip saddr ${privateV4} tcp dport { 47984, 47989, 48010 } accept
    ip saddr ${privateV4} udp dport { 47998-48000, 48002, 48010 } accept
    ip6 saddr ${privateV6} tcp dport { 47984, 47989, 48010 } accept
    ip6 saddr ${privateV6} udp dport { 47998-48000, 48002, 48010 } accept
  ''
  # Your own devices over Tailscale, from anywhere.
  + lib.optionalString config.dotfiles.network.tailscale ''
    iifname "tailscale0" tcp dport { 47984, 47989, 48010 } accept
    iifname "tailscale0" udp dport { 47998-48000, 48002, 48010 } accept
  ''
  );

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
