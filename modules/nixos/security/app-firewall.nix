# OpenSnitch: an outbound application firewall. The first time a program
# connects somewhere, a dialog asks whether to allow it (the tray app is
# started by Home Manager, modules/home/security.nix). Without an answer, or
# before login, the connection is denied, except for the system services
# allowed below.
#
# Rules match the program's exact Nix store path, so a lookalike binary can't
# borrow them; NixOS rewrites them on every rebuild.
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
    };
  };
}
