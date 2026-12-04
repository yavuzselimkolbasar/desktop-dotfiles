{ ... }:

{
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;

    # Device rules for the original desktop. Rules that match no device are
    # ignored, so these are harmless on other machines.
    wireplumber.extraConfig."50-device-rules" = {
      "monitor.alsa.rules" = [
        {
          # GPU HDMI/DP audio outputs
          matches = [
            { "device.name" = "alsa_card.pci-0000_01_00.1"; }
            { "device.name" = "alsa_card.pci-0000_06_00.1"; }
          ];
          actions.update-props."device.disabled" = true;
        }
        {
          matches = [ { "device.name" = "alsa_card.usb-HP__Inc_HyperX_Cloud_II_Wireless_0-00"; } ];
          actions.update-props = {
            "device.profile" = "output:analog-stereo+input:mono-fallback";
            "api.acp.auto-profile" = false;
            "api.acp.hidden-ports" = "iec958-stereo-output";
          };
        }
        {
          matches = [ { "device.name" = "alsa_card.pci-0000_00_1f.3"; } ];
          actions.update-props = {
            "device.profile" = "output:analog-stereo";
            "api.acp.auto-profile" = false;
            "api.acp.hidden-ports" = "iec958-stereo-output";
          };
        }
      ];
    };
  };
}
