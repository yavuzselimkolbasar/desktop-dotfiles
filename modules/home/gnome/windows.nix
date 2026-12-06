{ ... }:

{
  dconf.settings = {
    "org/gnome/desktop/wm/preferences" = {
      button-layout = "appmenu:minimize,maximize,close";
      focus-mode = "mouse";
      mouse-button-modifier = "<Alt>";
      num-workspaces = 4;
    };

    "org/gnome/mutter" = {
      attach-modal-dialogs = false;
      center-new-windows = true;
      dynamic-workspaces = false;
      edge-tiling = false; # Tiling Shell handles snapping
      overlay-key = "Super_L";
    };
  };
}
