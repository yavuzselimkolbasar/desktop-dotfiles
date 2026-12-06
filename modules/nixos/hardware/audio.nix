{ ... }:

let
  # Device rules for the original desktop. Rules that match no device are
  # ignored, so they are harmless on other machines.
  hideIec958 = profile: {
    "device.profile" = profile;
    "api.acp.auto-profile" = false;
    "api.acp.hidden-ports" = "iec958-stereo-output";
  };
in
{
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;

    wireplumber.extraConfig."50-device-rules"."monitor.alsa.rules" = [
      {
        # GPU HDMI/DisplayPort audio
        matches = [
          { "device.name" = "alsa_card.pci-0000_01_00.1"; }
          { "device.name" = "alsa_card.pci-0000_06_00.1"; }
        ];
        actions.update-props."device.disabled" = true;
      }
      {
        matches = [ { "device.name" = "alsa_card.usb-HP__Inc_HyperX_Cloud_II_Wireless_0-00"; } ];
        actions.update-props = hideIec958 "output:analog-stereo+input:mono-fallback";
      }
      {
        matches = [ { "device.name" = "alsa_card.pci-0000_00_1f.3"; } ];
        actions.update-props = hideIec958 "output:analog-stereo";
      }
    ];
  };
}
