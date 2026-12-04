{
  description = "GNOME desktop on NixOS, plus an automated installer ISO";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    # Do NOT make this follow our nixpkgs: the `pinned` overlay relies on its
    # own nixpkgs so the kernel comes from the binary cache instead of being
    # compiled locally.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      # Every directory in ./hosts is a machine. The directory name is the hostname.
      hostNames = lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts));

      mkHost =
        name:
        let
          hostConfig = import ./lib/host-defaults.nix // import ./hosts/${name}/vars.nix // { hostname = name; };
        in
        lib.nixosSystem {
          specialArgs = { inherit inputs hostConfig; };
          modules = [
            ./modules
            ./hosts/${name}
          ];
        };
    in
    {
      nixosConfigurations = lib.genAttrs hostNames mkHost // {
        installer = lib.nixosSystem {
          specialArgs = { inherit inputs self; };
          modules = [ ./installer/iso.nix ];
        };
      };

      packages.${system} = {
        iso = self.nixosConfigurations.installer.config.system.build.isoImage;
        default = self.packages.${system}.iso;
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
