# dots command
{
  config,
  lib,
  pkgs,
  ...
}:

let
  source = config.dotfiles.source;

  sync = pkgs.writeShellApplication {
    name = "dots-sync";
    runtimeInputs = with pkgs; [
      coreutils
      git
    ];
    runtimeEnv = {
      FLAKE = "/etc/nixos";
      HOST = config.networking.hostName;
      REPO = toString source.repository;
      BRANCH = source.branch;
    };
    text = builtins.readFile ./sync.sh;
  };

  dots = pkgs.writeShellApplication {
    name = "dots";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gawk
      gnugrep
      util-linux
      systemd
      efibootmgr
      e2fsprogs
      nh
    ];
    runtimeEnv = {
      FLAKE = "/etc/nixos";
      HOST = config.networking.hostName;
      SYNC = lib.optionalString (source.repository != null) (lib.getExe sync);
    };
    text = builtins.readFile ./dots.sh;
  };
in
{
  environment.systemPackages = [ dots ];

  systemd.services.nixos-upgrade.preStart = lib.mkIf (
    config.system.autoUpgrade.enable && source.repository != null
  ) (lib.mkBefore "${lib.getExe sync} || true");
}
