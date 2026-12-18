# UniRig
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  rev = "6793c6640ff01c8fb389f3993434124bb43d2933";
  src = pkgs.fetchFromGitHub {
    owner = "VAST-AI-Research";
    repo = "UniRig";
    inherit rev;
    hash = "sha256-9dCIPfigBGSpmCGeSuNg4353TvC1/C+Fcywh7aaeKgU=";
  };

  context = pkgs.runCommand "unirig-build-context" { } ''
    mkdir $out
    cp ${./Containerfile} $out/Containerfile
    cp -r ${src} $out/unirig
  '';

  unirig = pkgs.writeShellApplication {
    name = "unirig";
    runtimeInputs = [ pkgs.coreutils ];
    runtimeEnv = {
      CONTEXT = context;
      BASE = "docker.io/pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime@sha256:c8268a92a69bd500f8be0e665b2630ee006dadaf7bfbc24249141b15ff622755";
      TAG = builtins.substring 0 12 (builtins.hashString "sha256" "${context}");
    };
    text = builtins.readFile ./unirig.sh;
  };
in
lib.mkIf (osConfig.dotfiles.features.development && osConfig.dotfiles.features.ai) {
  home.packages = [ unirig ];
}
