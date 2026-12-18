# Gaming
{
  config,
  lib,
  pkgs,
  ...
}:

let
  streaming = config.dotfiles.features.streaming;
  tailscaleInGameMode =
    config.dotfiles.network.tailscale && config.dotfiles.network.tailscaleGameModeOnly;
  tailscale = "${config.services.tailscale.package}/bin/tailscale";
  nvidia = config.dotfiles.hardware.gpu == "nvidia";
  privateV4 = "{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 }";
  privateV6 = "{ fe80::/10, fc00::/7 }";

  gameModeSession = pkgs.writeShellScript "steam-game-mode" ''
    # On Game Mode's own screen (started from the desktop), hide the text
    # console's blinking cursor while gamescope starts: a plain black screen.
    if [ -t 0 ]; then
      printf '\033[?25l\033[2J' >/dev/tty || true
    fi

    # Only one Steam can run. A desktop Steam (still open, or left over after
    # a logout) would take over this session's start command ("Steam is
    # already running") and Game Mode would close at once. The desktop
    # launcher already closed it cleanly (enterGameMode); this is the fallback
    # for the login screen, forcing it if it hangs. A forced stop makes Steam
    # verify its files on the next start, which is slower.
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

    # What runs only while in Game Mode, undone when the session ends.
    ${lib.optionalString tailscaleInGameMode ''
      # Connect (logged in once beforehand); a failure must not stop Game Mode.
      ${tailscale} up --accept-dns=false --timeout=20s || true
    ''}
    ${lib.optionalString streaming ''
      systemctl --user start sunshine.service
    ''}
    trap '${lib.optionalString streaming "systemctl --user stop sunshine.service;"} ${lib.optionalString tailscaleInGameMode "${tailscale} down;"} true' EXIT
    # -steamos3: Steam behaves as on SteamOS. Without it Steam has no "Switch
    # to Desktop" that works (it never runs steamos-session-select below).
    gamescope --steam --adaptive-sync -- steam -tenfoot -steamos3 -pipewire-dmabuf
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

  switchTo =
    session: quit:
    pkgs.writeShellScript "switch-to-${session}" ''
      ${pkgs.systemd}/bin/busctl call org.freedesktop.Accounts \
        /org/freedesktop/Accounts/User$(${pkgs.coreutils}/bin/id -u) \
        org.freedesktop.Accounts.User SetSession s ${session} || true
      ${quit}
    '';

  steamos-session-select = pkgs.writeShellScriptBin "steamos-session-select" ''
    exec ${switchTo "gnome" "steam -shutdown"}
  '';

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

  enterGameMode = pkgs.writeShellScript "enter-game-mode" ''
    if ${pkgs.systemd}/bin/systemctl is-active --quiet game-mode.service; then
      for s in $(${pkgs.systemd}/bin/loginctl list-sessions --no-legend | ${pkgs.gawk}/bin/awk '{ print $1 }'); do
        if [ "$(${pkgs.systemd}/bin/loginctl show-session "$s" -p VTNr --value)" = ${vt} ]; then
          exec ${pkgs.systemd}/bin/loginctl activate "$s"
        fi
      done
    fi

    # Close the desktop Steam first, from here: in the desktop session
    # `steam -shutdown` reaches it and it quits cleanly in a few seconds.
    # From Game Mode's own session it can't, which meant a 10 second wait and
    # a forced stop (and Steam then verifies its files on the next start).
    uid=$(${pkgs.coreutils}/bin/id -u)
    if ${pkgs.procps}/bin/pgrep -u "$uid" -x steam >/dev/null; then
      steam -shutdown || true
      for _ in $(${pkgs.coreutils}/bin/seq 60); do
        ${pkgs.procps}/bin/pgrep -u "$uid" -x steam >/dev/null || break
        ${pkgs.coreutils}/bin/sleep 0.25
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
    noDisplay = true;
  };
in
lib.mkIf config.dotfiles.features.gaming {
  programs.steam = {
    enable = true;
    package = pkgs.steam.override {
      extraLibraries = p: [ p.freetype ];
    };
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = false;

    extraPackages = [ steamos-session-select ];
  };

  services.displayManager.sessionPackages = [ gameModeSessionFile ];
  environment.systemPackages = [ gameModeLauncher ];

  systemd.services.game-mode = {
    description = "Steam Game Mode";
    after = [
      "systemd-user-sessions.service"
      "systemd-logind.service"
    ];
    wants = [ "systemd-logind.service" ];
    conflicts = [ "getty@tty${vt}.service" ];
    restartIfChanged = false;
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
      ExecStartPre = [
        "+${rememberDesktop}"
        "+${pkgs.kbd}/bin/chvt ${vt}"
      ];
      ExecStart = gameModeSession;
      ExecStopPost = "+${backToDesktop}";
    };
  };
  security.pam.services.game-mode.startSession = true;

  security.polkit.extraConfig = ''
    polkit.addRule(function (action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "game-mode.service" &&
          subject.user == "${user}") {
        return polkit.Result.YES;
      }
    });
  '';

  services.sunshine = lib.mkIf streaming {
    enable = true;
    package = if nvidia then pkgs.sunshine.override { cudaSupport = true; } else pkgs.sunshine;
    capSysAdmin = true;
    autoStart = false;
    openFirewall = false;
    settings = {
      sunshine_name = config.networking.hostName;
      capture = "kms";
      encoder = if nvidia then "nvenc" else "vaapi";
      origin_web_ui_allowed = "pc";
    };
  };
  systemd.user.services.sunshine = lib.mkIf streaming {
    wantedBy = lib.mkForce [ ];
    wants = lib.mkForce [ ];
    partOf = lib.mkForce [ ];
    after = lib.mkForce [ ];
  };
  networking.firewall.extraInputRules = lib.mkIf streaming (
    ''
      ip saddr ${privateV4} tcp dport { 47984, 47989, 48010 } accept
      ip saddr ${privateV4} udp dport { 47998-48000, 48002, 48010 } accept
      ip6 saddr ${privateV6} tcp dport { 47984, 47989, 48010 } accept
      ip6 saddr ${privateV6} udp dport { 47998-48000, 48002, 48010 } accept
    ''
    + lib.optionalString config.dotfiles.network.tailscale ''
      iifname "tailscale0" tcp dport { 47984, 47989, 48010 } accept
      iifname "tailscale0" udp dport { 47998-48000, 48002, 48010 } accept
    ''
  );

  services.tailscale.extraSetFlags = lib.mkIf tailscaleInGameMode [
    "--operator=${config.dotfiles.user.name}"
  ];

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
