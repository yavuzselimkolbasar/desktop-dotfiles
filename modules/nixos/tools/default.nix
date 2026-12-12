{ config, pkgs, ... }:

let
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
    };
    text = builtins.readFile ./dots.sh;
  };
in
{
  environment.systemPackages = [ dots ];
}
