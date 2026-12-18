# Security: privileges
{ ... }:

{
  security.sudo.enable = false;
  security.sudo-rs = {
    enable = true;
    execWheelOnly = true;
  };

  services.dbus.implementation = "broker";

  security.protectKernelImage = true;
}
