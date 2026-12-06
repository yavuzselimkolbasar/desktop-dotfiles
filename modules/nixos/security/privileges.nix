{ ... }:

{
  # sudo-rs: memory-safe sudo, usable only by the wheel group.
  security.sudo.enable = false;
  security.sudo-rs = {
    enable = true;
    execWheelOnly = true;
  };

  services.dbus.implementation = "broker";

  # Blocks replacing the running kernel (kexec) and hibernation images.
  security.protectKernelImage = true;
}
