{ config, lib, pkgs, ... }:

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

  # Early KMS: the splash and LUKS prompt run at native resolution. (nvidia_uvm,
  # for CUDA and NVENC, loads later when first needed.)
  boot.initrd.kernelModules = lib.mkIf isNvidia [
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
  ];

  # PAT memory mapping: faster CPU-GPU transfers than the old MTRR path.
  boot.extraModprobeConfig = lib.mkIf isNvidia "options nvidia NVreg_UsePageAttributeTable=1";

  # Video decoding on the GPU (VA-API) for native apps comes from
  # hardware.nvidia.videoAcceleration (on by default): less CPU, less heat.
  environment.sessionVariables = lib.mkIf isNvidia {
    LIBVA_DRIVER_NAME = "nvidia";
    NVD_BACKEND = "direct";
    # A 12 GB shader cache that is never trimmed: compiled shaders survive
    # between sessions, so games stutter less after the first run.
    __GL_SHADER_DISK_CACHE_SIZE = "12000000000";
    __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
  };
}
