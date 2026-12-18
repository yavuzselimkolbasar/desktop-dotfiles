# CPU
{ config, ... }:

let
  cpu = config.dotfiles.hardware.cpu;
in
{
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = cpu == "intel";
  hardware.cpu.amd.updateMicrocode = cpu == "amd";

  services.fwupd.enable = true;
}
