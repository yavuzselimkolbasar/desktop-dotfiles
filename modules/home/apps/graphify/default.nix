# Graphify
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  src = pkgs.fetchFromGitHub {
    owner = "Graphify-Labs";
    repo = "graphify";
    rev = "27692ddcecec0e183315329e8f418a7c1ff62244";
    hash = "sha256-ODJ6DGp4UiQlSaEFPiqJDoNi6//M0OBu6+cEU69kHQI=";
  };

  context = pkgs.runCommand "graphify-build-context" { } ''
    mkdir $out
    cp ${./Containerfile} $out/Containerfile
    cp -r ${src} $out/graphify
  '';

  graphify = pkgs.writeShellApplication {
    name = "graphify";
    runtimeInputs = [ pkgs.coreutils ];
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
