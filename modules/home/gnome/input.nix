# GNOME input
{ lib, osConfig, ... }:

let
  kb = osConfig.dotfiles.locale.keyboard;
  layout = if kb.variant == "" then kb.layout else "${kb.layout}+${kb.variant}";
in
{
  dconf.settings = {
    "org/gnome/desktop/input-sources" = {
      sources = [
        (lib.hm.gvariant.mkTuple [
          "xkb"
          layout
        ])
      ];
      xkb-options = [
        "terminate:ctrl_alt_bksp"
        "lv3:ralt_switch"
      ];
    };

    "org/gnome/desktop/peripherals/mouse" = {
      accel-profile = "flat";
      double-click = 357;
    };

    "org/gnome/desktop/peripherals/touchpad".two-finger-scrolling-enabled = true;
  };
}
