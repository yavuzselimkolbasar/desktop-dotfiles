# `unirig <model>`: automatic rigging (skeleton + skinning) of 3D models with
# UniRig (https://github.com/VAST-AI-Research/UniRig, MIT) on the NVIDIA GPU,
# in Podman: its PyTorch/CUDA wheels don't run on NixOS directly. Everything
# is pinned: the source commit, the PyTorch base image by digest, and the
# wheels in ./Containerfile. See ./unirig.sh for usage.
{ lib, osConfig, pkgs, ... }:

let
  rev = "6793c6640ff01c8fb389f3993434124bb43d2933";
  src = pkgs.fetchFromGitHub {
    owner = "VAST-AI-Research";
    repo = "UniRig";
    inherit rev;
    hash = "sha256-9dCIPfigBGSpmCGeSuNg4353TvC1/C+Fcywh7aaeKgU=";
  };

  # What `podman build` sees: the Containerfile and the source as ./unirig.
  context = pkgs.runCommand "unirig-build-context" { } ''
    mkdir $out
    cp ${./Containerfile} $out/Containerfile
    cp -r ${src} $out/unirig
  '';

  unirig = pkgs.writeShellApplication {
    name = "unirig";
    runtimeInputs = [ pkgs.coreutils ]; # podman comes from the system
    runtimeEnv = {
      CONTEXT = context;
      BASE = "docker.io/pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime@sha256:c8268a92a69bd500f8be0e665b2630ee006dadaf7bfbc24249141b15ff622755";
      # A new tag whenever the source or the Containerfile changes, so the
      # image is rebuilt then and only then.
      TAG = builtins.substring 0 12 (builtins.hashString "sha256" "${context}");
    };
    text = builtins.readFile ./unirig.sh;
  };
in
# The GPU route needs the NVIDIA container toolkit (modules/nixos/development).
lib.mkIf (osConfig.dotfiles.features.development && osConfig.dotfiles.features.ai) {
  home.packages = [ unirig ];
}
