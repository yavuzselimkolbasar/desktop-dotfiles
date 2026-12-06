{ config, ... }:

let
  cpu = config.dotfiles.hardware.cpu;
in
{
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = cpu == "intel";
  hardware.cpu.amd.updateMicrocode = cpu == "amd";

  boot.kernelModules = [ (if cpu == "intel" then "kvm-intel" else "kvm-amd") ];

  # Firmware/UEFI updates through GNOME Software or `fwupdmgr`.
  services.fwupd.enable = true;
}
