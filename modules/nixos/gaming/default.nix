{
  config,
  lib,
  pkgs,
  ...
}:

let
  streaming = config.dotfiles.features.streaming;
  # Tailscale connected only while in Game Mode (dotfiles.network.tailscaleGameModeOnly).
  tailscaleInGameMode =
    config.dotfiles.network.tailscale && config.dotfiles.network.tailscaleGameModeOnly;
  tailscale = "${config.services.tailscale.package}/bin/tailscale";
  nvidia = config.dotfiles.hardware.gpu == "nvidia";
  privateV4 = "{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 }";
  privateV6 = "{ fe80::/10, fc00::/7 }";

  # Game Mode itself: what NixOS's gamescopeSession runs, plus Sunshine (and
  # optionally Tailscale) for the length of the session only.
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

  # The Game Mode button in the start menu: start Game Mode, or bring it back to the
  # front if it is already running.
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
    # Hidden from the app grid and search: it is a button in ArcMenu instead
    # (modules/home/gnome/extensions/arcmenu.nix), which still finds it by name.
    noDisplay = true;
  };
in
lib.mkIf config.dotfiles.features.gaming {
  programs.steam = {
    enable = true;
    # Steam's updater is a 32-bit program that draws its text and progress bar
    # with FreeType. Without the 32-bit library its window stays blank, so a
    # long client update in Game Mode looks like a frozen black screen.
    # extraLibraries adds it for both 32 and 64 bit.
    package = pkgs.steam.override {
      extraLibraries = p: [ p.freetype ];
    };
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = false; # not used; per-game fixes go through Proton-GE

    extraPackages = [ steamos-session-select ];
  };

  # Game Mode: the Steam Deck interface. Click the Game Mode button in the start menu;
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

  # Lets the Game Mode session (your user) connect and disconnect Tailscale
  # without sudo. Applied when tailscaled starts.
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
