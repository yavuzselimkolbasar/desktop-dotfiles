{ config, lib, pkgs, inputs, ... }:

let
  kernel = config.dotfiles.kernel;
  isCachy = lib.hasPrefix "cachyos" kernel;
in
{
  # The pinned overlay builds against the same nixpkgs as the binary cache,
  # so the kernel is downloaded instead of compiled.
  nixpkgs.overlays = lib.optional isCachy inputs.nix-cachyos-kernel.overlays.pinned;

  nix.settings = lib.mkIf isCachy {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };

  boot.kernelPackages =
    if isCachy then
      pkgs.cachyosKernels."linuxPackages-${kernel}"
    else if kernel == "latest" then
      pkgs.linuxPackages_latest
    else
      pkgs.linuxPackages;
}
