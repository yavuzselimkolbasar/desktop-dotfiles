# `graphify`: a queryable knowledge graph of a codebase
# (https://github.com/Graphify-Labs/graphify, Apache-2.0), so AI agents ask
# the graph ("what calls X", "what does changing Y affect") instead of
# grepping files. The pinned CLI runs in Podman (its tree-sitter grammar
# wheels need a glibc distro), offline. Projects say how agents use it in
# their own AGENTS.md; the upstream skill is not installed, because it
# pip-installs graphify into whatever Python it finds. See ./graphify.sh.
{ lib, osConfig, pkgs, ... }:

let
  src = pkgs.fetchFromGitHub {
    owner = "Graphify-Labs";
    repo = "graphify";
    rev = "27692ddcecec0e183315329e8f418a7c1ff62244"; # 0.9.130
    hash = "sha256-ODJ6DGp4UiQlSaEFPiqJDoNi6//M0OBu6+cEU69kHQI=";
  };

  context = pkgs.runCommand "graphify-build-context" { } ''
    mkdir $out
    cp ${./Containerfile} $out/Containerfile
    cp -r ${src} $out/graphify
  '';

  graphify = pkgs.writeShellApplication {
    name = "graphify";
    runtimeInputs = [ pkgs.coreutils ]; # podman comes from the system
    runtimeEnv = {
      CONTEXT = context;
      TAG = builtins.substring 0 12 (builtins.hashString "sha256" "${context}");
    };
    text = builtins.readFile ./graphify.sh;
  };
in
lib.mkIf (osConfig.dotfiles.features.development && osConfig.dotfiles.features.ai) {
  home.packages = [ graphify ];
}
