{ inputs, hostConfig, ... }:

{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    # Move conflicting files aside instead of failing activation.
    backupFileExtension = "hm-backup";
    extraSpecialArgs = { inherit inputs hostConfig; };
    sharedModules = [ inputs.nix-flatpak.homeManagerModules.nix-flatpak ];
    users.${hostConfig.username} = import ../home;
  };
}
