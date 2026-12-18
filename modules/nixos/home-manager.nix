# Home Manager (system)
{ config, inputs, ... }:

{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    extraSpecialArgs = { inherit inputs; };
    sharedModules = [ inputs.nix-flatpak.homeManagerModules.nix-flatpak ];
    users.${config.dotfiles.user.name} = import ../home;
  };
}
