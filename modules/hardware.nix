{ config, lib, hostConfig, ... }:

let
  isNvidia = hostConfig.gpu == "nvidia";
in
{
  # ==================================================
  # CPU & FIRMWARE
  # ==================================================
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = hostConfig.cpu == "intel";
  hardware.cpu.amd.updateMicrocode = hostConfig.cpu == "amd";

  services.fwupd.enable = true; # firmware/UEFI updates through GNOME Software or `fwupdmgr`

  # ==================================================
  # GRAPHICS
  # ==================================================
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.amdgpu.initrd.enable = hostConfig.gpu == "amd";

  services.xserver.videoDrivers = lib.mkIf isNvidia [ "nvidia" ];

  hardware.nvidia = lib.mkIf isNvidia {
    modesetting.enable = true;
    open = hostConfig.nvidiaOpen;
    # Saves VRAM on suspend so Wayland sessions survive suspend/resume.
    powerManagement.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  # Early KMS so the boot splash and LUKS prompt use the native resolution.
  boot.initrd.kernelModules = lib.mkIf isNvidia [
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
  ];

  # ==================================================
  # STORAGE
  # ==================================================
  services.fstrim.enable = true;
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
  };

  fileSystems = lib.mapAttrs (
    _: disk:
    {
      options = [
        "nofail"
        "x-gvfs-show"
      ];
    }
    // disk
  ) hostConfig.extraDisks;

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  # ==================================================
  # PERIPHERALS
  # ==================================================
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  services.upower.enable = true;

  # Mouse configuration tool access (vendor 373b). `uaccess` gives the logged-in
  # user access instead of making the device world-writable (MODE=0666).
  services.udev.extraRules = ''
    KERNEL=="hidraw*", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="11d9", TAG+="uaccess"
    KERNEL=="hidraw*", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="1201", TAG+="uaccess"
  '';
}
