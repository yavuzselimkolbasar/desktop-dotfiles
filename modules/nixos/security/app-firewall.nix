# OpenSnitch: an outbound application firewall. The first time a program
# connects somewhere, a dialog asks whether to allow it (the tray app is
# started by Home Manager, modules/home/security.nix). Without an answer, or
# before login, the connection is denied, except for the system services
# allowed below.
#
# Rules match the program's exact Nix store path, so a lookalike binary can't
# borrow them; NixOS rewrites them on every rebuild. Steam is the exception:
# its folders are allowed as a whole, for Game Mode (005-steam).
{ config, lib, ... }:

let
  sec = config.dotfiles.security;

  allowPath = name: path: {
    inherit name;
    enabled = true;
    action = "allow";
    duration = "always";
    operator = {
      type = "simple";
      operand = "process.path";
      sensitive = false;
      data = path;
    };
  };

  systemd = config.systemd.package;
  home = "/home/${config.dotfiles.user.name}";
in
lib.mkIf sec.appFirewall {
  services.opensnitch = {
    enable = true;
    settings = {
      DefaultAction = "deny";
      DefaultDuration = "once";
      InterceptUnknown = false;
      # `proc` works with every kernel. `ebpf` would need a module compiled
      # for the CachyOS kernel on each kernel update.
      ProcMonitorMethod = "proc";
      Firewall = "nftables";
      LogLevel = 2;
    };

    rules = {
      # Programs running as root can already change these rules.
      "000-root" = {
        name = "000-root";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "simple";
          operand = "user.id";
          sensitive = false;
          data = "0";
        };
      };
      "001-dns" = allowPath "001-dns" "${systemd}/lib/systemd/systemd-resolved";
      "002-time" = allowPath "002-time" "${systemd}/lib/systemd/systemd-timesyncd";
      # bin/flatpak is a wrapper script; the program that connects is .flatpak-wrapped.
      "003-flatpak" = allowPath "003-flatpak" "${config.services.flatpak.package}/bin/.flatpak-wrapped";
    }
    // lib.optionalAttrs sec.antivirus.enable {
      "004-clamav" = allowPath "004-clamav" "${config.services.clamav.package}/bin/freshclam";
    }
    # Steam, its games and Proton always get network: in Game Mode there is no
    # desktop to show the prompt, and a game would just fail to connect.
    # Anything else (other launchers, tools) still asks.
    // lib.optionalAttrs config.dotfiles.features.gaming {
      "005-steam" = {
        name = "005-steam";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "regexp";
          operand = "process.path";
          sensitive = false;
          data = lib.concatStringsSep "|" [
            "^${lib.escapeRegex home}/\\.local/share/Steam/" # Steam, its runtime, Valve's Proton, games
            "/steamapps/common/" # games in other Steam libraries
            "^/nix/store/[a-z0-9]{32}-proton-ge-bin" # Proton-GE
          ];
        };
      };
    }
    # Sunshine sends the stream to Moonlight devices on local and private
    # networks and Tailscale only; Game Mode has no prompt to ask.
    // lib.optionalAttrs (config.dotfiles.features.gaming && config.dotfiles.features.streaming) {
      "006-sunshine" = {
        name = "006-sunshine";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "list";
          operand = "list";
          sensitive = false;
          list = [
            {
              type = "regexp";
              operand = "process.path";
              sensitive = false;
              data = "^/nix/store/[a-z0-9]{32}-sunshine-[^/]+/bin/sunshine$"; # the capability wrapper starts this
            }
            {
              type = "regexp";
              operand = "dest.ip";
              sensitive = false;
              data = "^(10\\.|192\\.168\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|100\\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\\.|fe80:|f[cd][0-9a-f]{2}:)"; # private, link-local and Tailscale (100.64.0.0/10, fd7a:...)
            }
          ];
        };
      };
    };
  };
}
