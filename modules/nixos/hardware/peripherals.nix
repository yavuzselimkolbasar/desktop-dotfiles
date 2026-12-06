{ ... }:

{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  services.upower.enable = true;

  # Mouse configuration tool (vendor 373b). `uaccess` grants the logged-in
  # user access, instead of making the device writable by everyone.
  services.udev.extraRules = ''
    KERNEL=="hidraw*", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="11d9", TAG+="uaccess"
    KERNEL=="hidraw*", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="1201", TAG+="uaccess"
  '';
}
