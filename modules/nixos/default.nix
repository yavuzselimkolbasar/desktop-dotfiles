# System modules
{ inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.lanzaboote.nixosModules.lanzaboote
    inputs.disko.nixosModules.disko

    ./options.nix

    ./system
    ./hardware
    ./desktop
    ./network
    ./security
    ./backup
    ./performance
    ./gaming
    ./development
    ./maintenance
    ./tools
    ./home-manager.nix
  ];
}
