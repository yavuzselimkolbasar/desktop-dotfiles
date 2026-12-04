{ inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.lanzaboote.nixosModules.lanzaboote
    inputs.disko.nixosModules.disko

    ./core.nix
    ./boot.nix
    ./disko.nix
    ./kernel.nix
    ./hardware.nix
    ./audio.nix
    ./desktop.nix
    ./gaming.nix
    ./network.nix
    ./security.nix
    ./performance.nix
    ./maintenance.nix
    ./home.nix
  ];
}
