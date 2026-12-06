# Helpers used by flake.nix.
{ self, inputs }:

let
  inherit (inputs.nixpkgs) lib;
in
rec {
  # Every directory in ./hosts is a machine; its name is the hostname.
  hostNames = lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../hosts));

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

  # A check that only *evaluates* a machine (fast, no download/build): it
  # fails on wrong option names, type errors and failed assertions.
  evalCheck =
    pkgs: name: system:
    pkgs.runCommand "eval-${name}" { } ''
      echo ${builtins.unsafeDiscardStringContext system.config.system.build.toplevel.drvPath} > $out
    '';

  # Markdown reference of every `dotfiles.*` option, rendered from options.nix.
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
