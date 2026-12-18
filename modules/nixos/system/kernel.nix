# Kernel
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  kernel = config.dotfiles.kernel;
  isCachy = lib.hasPrefix "cachyos" kernel;
in
{
  nixpkgs.overlays = lib.optional isCachy inputs.nix-cachyos-kernel.overlays.pinned;

  nix.settings = lib.mkIf isCachy {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };

  assertions = [
    {
      assertion =
        isCachy
        || lib.elem kernel [
          "latest"
          "default"
        ];
      message = "dotfiles.kernel = \"${kernel}\" is not a kernel: use a cachyos-* variant, \"latest\" or \"default\".";
    }
  ];

  boot.kernelPackages =
    if isCachy then
      pkgs.cachyosKernels."linuxPackages-${kernel}"
    else if kernel == "latest" then
      pkgs.linuxPackages_latest
    else
      pkgs.linuxPackages;
}
