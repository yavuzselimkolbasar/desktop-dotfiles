# Tiling Shell
{ lib, ... }:

let
  inherit (lib.hm.gvariant) mkUint32;

  tile = x: y: width: height: groups: {
    inherit
      x
      y
      width
      height
      groups
      ;
  };

  layouts = [
    {
      id = "Layout 1";
      tiles = [
        (tile 0 0 0.50625 1 [ 1 ])
        (tile 0.50625 0 0.49375 1 [ 1 ])
      ];
    }
    {
      id = "696433";
      tiles = [
        (tile 0 0 0.49375 1 [ 1 ])
        (tile 0.49375 0 0.50625 0.5 [
          2
          1
        ])
        (tile 0.49375 0.5 0.50625 0.5 [
          2
          1
        ])
      ];
    }
    {
      id = "746584";
      tiles = [
        (tile 0 0 0.5 0.5 [
          1
          2
        ])
        (tile 0.5 0 0.5 0.5 [
          3
          1
        ])
        (tile 0 0.5 0.5 0.5 [
          2
          1
        ])
        (tile 0.5 0.5 0.5 0.5 [
          3
          1
        ])
      ];
    }
  ];
in
{
  dconf.settings."org/gnome/shell/extensions/tilingshell" = {
    layouts-json = builtins.toJSON layouts;
    selected-layouts = [
      [
        "Layout 1"
        "Layout 1"
      ]
      [
        "Layout 1"
        "Layout 1"
      ]
    ];
    inner-gaps = mkUint32 0;
    outer-gaps = mkUint32 0;
    edge-tiling-mode = "default";
    edge-tiling-offset = mkUint32 50;
    quarter-tiling-threshold = mkUint32 30;
    snap-assist-sync-layout = true;
    enable-blur-selected-tilepreview = true;
    enable-blur-snap-assistant = true;
    window-use-custom-border-color = false;
    show-indicator = false;
  };
}
