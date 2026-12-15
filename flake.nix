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

    # Not following our nixpkgs on purpose: its `pinned` overlay must use its
    # own nixpkgs so the kernel comes from the binary cache.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      dots = import ./lib { inherit self inputs; };
      iso = self.nixosConfigurations.installer.config.system.build.isoImage;
    in
    {
      # Machines (one per folder in ./hosts) + the installer ISO system.
      nixosConfigurations = dots.hosts // {
        installer = lib.nixosSystem {
          specialArgs = { inherit inputs self; };
          modules = [ ./installer/iso.nix ];
        };
      };

      packages.${system} = {
        inherit iso;
        default = iso;
        docs = dots.optionsDoc pkgs; # nix build .#docs
      };

      # nix run .#vm — boot the installer ISO in a local QEMU VM (Linux only).
      apps.${system}.vm = {
        type = "app";
        program = lib.getExe (pkgs.callPackage ./installer/vm.nix { inherit iso; });
        meta.description = "Boot the installer ISO in a QEMU VM";
      };

      # nix flake check — fast: evaluates every machine, lints the shell scripts.
      checks.${system} = lib.mapAttrs' (name: host: lib.nameValuePair "host-${name}" (dots.evalCheck pkgs name host)) dots.hosts // {
        shellcheck = pkgs.runCommand "shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
          shellcheck --shell=bash \
            ${./installer/install.sh} \
            ${./modules/nixos/tools/dots.sh} \
            ${./modules/nixos/tools/sync.sh} \
            ${./modules/nixos/security/alert.sh} \
            ${./modules/nixos/security/alert-watch.sh} \
            ${./modules/home/flatpak-audit.sh} \
            ${./modules/nixos/development/x86sim.sh} \
            ${./modules/home/apps/apple/iphone-screen.sh} \
            ${./modules/home/apps/apple/apple-dev.sh} \
            ${./modules/home/apps/roblox/roblox-studio-mcp.sh} \
            ${./modules/home/apps/roblox/roblox-check.sh} \
            ${./modules/home/apps/roblox/roblox-dev.sh} \
            ${./modules/home/apps/skillspector.sh} \
            ${./modules/home/apps/unirig/unirig.sh} \
            ${./modules/home/apps/graphify/graphify.sh} \
            ${./modules/home/apps/vodka/vodka-sandbox.sh}
          touch $out
        '';

        # Builds falco.yaml, which runs `falco --validate` on every rule
        # (including the ransomware trap): a bad rule fails here, not at install.
        falco-rules = self.nixosConfigurations.example.config.environment.etc."falco/falco.yaml".source;

        # The ArcMenu build from extensions.gnome.org (modules/home/gnome/extensions).
        arcmenu = lib.findFirst (p: (p.extensionUuid or null) == "arcmenu@arcmenu.com") (throw "ArcMenu missing") (
          self.nixosConfigurations.example.config.home-manager.users.user.home.packages
        );

        # Every VSCodium extension, including the ones pinned from Open VSX
        # (modules/home/apps/development.nix): a stale checksum fails here.
        vscodium-extensions = pkgs.linkFarmFromDrvs "vscodium-extensions" self.nixosConfigurations.example.config.home-manager.users.user.programs.vscode.profiles.default.extensions;
      };

      # nix develop — everything needed to work on this repo.
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          nixfmt-tree
          nil
          shellcheck
          nh
          git
        ];
      };

      formatter.${system} = pkgs.nixfmt-tree; # nix fmt
    };
}
