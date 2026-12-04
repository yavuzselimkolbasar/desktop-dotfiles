{ lib, pkgs, inputs, hostConfig, ... }:

let
  k = hostConfig.kernel;
  isCachy = lib.hasPrefix "cachyos" k;
in
{
  # The pinned overlay builds against the same nixpkgs as the binary cache, so
  # the kernel is downloaded instead of compiled (that used to take hours).
  nixpkgs.overlays = lib.optionals isCachy [ inputs.nix-cachyos-kernel.overlays.pinned ];

  nix.settings = lib.mkIf isCachy {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };

  boot.kernelPackages =
    if isCachy then
      pkgs.cachyosKernels."linuxPackages-${k}"
    else if k == "latest" then
      pkgs.linuxPackages_latest
    else
      pkgs.linuxPackages;
}
