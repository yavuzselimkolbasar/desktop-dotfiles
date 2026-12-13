# One way to report a security event, used by every layer: `dots-alert`
# logs it (journalctl -t dots-alert) and shows a desktop notification.
# `dots-alert-watch` feeds Falco and ClamAV findings into it.
{ config, lib, pkgs, ... }:

let
  sec = config.dotfiles.security;

  alert = pkgs.writeShellApplication {
    name = "dots-alert";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      libnotify
    ];
    runtimeEnv.USER_NAME = config.dotfiles.user.name;
    text = builtins.readFile ./alert.sh;
  };

  watch = pkgs.writeShellApplication {
    name = "dots-alert-watch";
    runtimeInputs = [
      alert
      pkgs.coreutils
      pkgs.gawk
      pkgs.jq
      pkgs.procps
      config.systemd.package
    ];
    runtimeEnv.USER_NAME = config.dotfiles.user.name;
    text = builtins.readFile ./alert-watch.sh;
  };

  watchedUnits =
    lib.optional sec.intrusionDetection "falco.service"
    ++ lib.optionals sec.antivirus.enable [
      "clamav-clamonacc.service"
      "clamdscan.service"
    ];
in
{
  options.dotfiles.internal = {
    alert = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      visible = false;
      default = alert;
      description = "The dots-alert command, for services that report security events.";
    };
    trapRule = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      internal = true;
      visible = false;
      default = "Ransomware trap touched";
      description = "Name of the ransomware-trap Falco rule.";
    };
  };

  config = lib.mkIf (watchedUnits != [ ]) {
    systemd.services.dots-alert-watch = {
      description = "Desktop notifications for security alerts";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-journald.service" ];
      serviceConfig = {
        ExecStart = "${lib.getExe watch} ${lib.escapeShellArgs watchedUnits}";
        Restart = "always";
        RestartSec = 5;
      };
    };
  };
}
