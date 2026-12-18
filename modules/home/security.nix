# User security
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  sec = osConfig.dotfiles.security;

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
