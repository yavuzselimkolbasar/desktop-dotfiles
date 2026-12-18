# Graphics
{
  config,
  lib,
  pkgs,
  ...
}:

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
    powerManagement.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  boot.initrd.kernelModules = lib.mkIf isNvidia [
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
  ];

  boot.extraModprobeConfig = lib.mkIf isNvidia "options nvidia NVreg_UsePageAttributeTable=1";

  environment.sessionVariables = lib.mkIf isNvidia {
    LIBVA_DRIVER_NAME = "nvidia";
    NVD_BACKEND = "direct";
    __GL_SHADER_DISK_CACHE_SIZE = "12000000000";
    __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
  };
}
