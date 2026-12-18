# Flake helpers
{ self, inputs }:

let
  inherit (inputs.nixpkgs) lib;
in
rec {
  hostNames = lib.attrNames (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../hosts)
  );

  mkHost =
    name:
    lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [
        ../modules/nixos
        ../hosts/${name}
        { networking.hostName = name; }
      ];
    };

  hosts = lib.genAttrs hostNames mkHost;

  evalCheck =
    pkgs: name: system:
    pkgs.runCommand "eval-${name}" { } ''
      echo ${builtins.unsafeDiscardStringContext system.config.system.build.toplevel.drvPath} > $out
    '';

  optionsDoc =
    pkgs:
    let
      doc = pkgs.nixosOptionsDoc {
        options = { inherit (self.nixosConfigurations.example.options) dotfiles; };
        transformOptions = opt: opt // { declarations = [ ]; };
      };
    in
    pkgs.runCommand "dotfiles-options.md" { } ''
      {
        echo "# Machine settings (\`dotfiles.*\`)"
        echo
        echo "Set these in \`hosts/<hostname>/default.nix\`. Generated from \`modules/nixos/options.nix\`."
        echo
        cat ${doc.optionsCommonMark}
      } > $out
    '';
}
