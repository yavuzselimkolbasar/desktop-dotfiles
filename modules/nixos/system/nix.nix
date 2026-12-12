{ ... }:

{
  nixpkgs.config.allowUnfree = true;

  nix = {
    channel.enable = false; # flakes only
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      allowed-users = [ "@wheel" ];
      trusted-users = [ "root" ];
    };
    optimise.automatic = true;
  };

  # nh: readable rebuild output, plus automatic garbage collection.
  programs.nh = {
    enable = true;
    flake = "/etc/nixos";
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
  };
}
