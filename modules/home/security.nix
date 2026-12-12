# User-side security:
# - the OpenSnitch tray app, which shows the "allow this connection?" dialogs
#   for the firewall in modules/nixos/security/app-firewall.nix;
# - flatpak-audit: every newly installed Flatpak is checked automatically and
#   you're told if it has broad access (it is sandboxed either way).
{ config, lib, osConfig, pkgs, ... }:

let
  sec = osConfig.dotfiles.security;

  # Apps installed by this configuration are known; only new ones are reported.
  declared = map (p: if builtins.isString p then p else p.appId) config.services.flatpak.packages;

  audit = pkgs.writeShellApplication {
    name = "flatpak-audit";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
      libnotify
      flatpak
    ];
    runtimeEnv.DECLARED = lib.concatStringsSep " " declared;
    text = builtins.readFile ./flatpak-audit.sh;
  };
in
{
  services.opensnitch-ui.enable = sec.appFirewall;

  systemd.user.services.flatpak-audit = lib.mkIf sec.sandboxFlatpaks {
    Unit.Description = "Check newly installed Flatpak apps";
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe audit;
    };
  };

  # Runs whenever an app is installed or removed.
  systemd.user.paths.flatpak-audit = lib.mkIf sec.sandboxFlatpaks {
    Unit.Description = "Watch for newly installed Flatpak apps";
    Path = {
      PathChanged = [
        "%h/.local/share/flatpak/app"
        "/var/lib/flatpak/app"
      ];
      Unit = "flatpak-audit.service";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
