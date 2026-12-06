{ config, lib, ... }:

let
  hw = config.dotfiles.hardware;
  isNvidia = hw.gpu == "nvidia";
in
{
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.amdgpu.initrd.enable = hw.gpu == "amd";

  services.xserver.videoDrivers = lib.mkIf isNvidia [ "nvidia" ];

  hardware.nvidia = lib.mkIf isNvidia {
    modesetting.enable = true;
    open = hw.nvidiaOpen;
    powerManagement.enable = true; # keeps VRAM across suspend on Wayland
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  # Early KMS: the splash and LUKS prompt run at native resolution.
  boot.initrd.kernelModules = lib.mkIf isNvidia [
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
  ];
}
