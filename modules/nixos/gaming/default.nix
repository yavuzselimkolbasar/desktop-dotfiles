{ config, lib, pkgs, ... }:

let
  streaming = config.dotfiles.features.streaming;
  nvidia = config.dotfiles.hardware.gpu == "nvidia";
  privateV4 = "{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 }";
  privateV6 = "{ fe80::/10, fc00::/7 }";

  # Game Mode itself: what NixOS's gamescopeSession runs, plus Sunshine for
  # the length of the session only.
  gameModeSession = pkgs.writeShellScript "steam-game-mode" ''
    # Logging out of the desktop doesn't end Steam. A Steam left running there
    # would take over this session's start command ("Steam is already
    # running") and Game Mode would close at once. Close it first, and force
    # it if it hangs.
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
    # Steam is asked to close first, so it can save and sync before the logout.
    exec = toString (switchTo "steam" "${pkgs.procps}/bin/pgrep -u \"$(${pkgs.coreutils}/bin/id -u)\" -x steam >/dev/null && steam -shutdown; ${pkgs.gnome-session}/bin/gnome-session-quit --logout --no-prompt");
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

  # Game Mode: the Steam Deck interface as its own session. Pick "Steam (Game
  # Mode)" with the gear on the login screen, or open "Game Mode" from the app
  # grid; Steam's "Switch to Desktop" comes back to GNOME.
  services.displayManager.sessionPackages = [ gameModeSessionFile ];
  environment.systemPackages = [ gameModeLauncher ];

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
