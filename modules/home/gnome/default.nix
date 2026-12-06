{
  imports = [
    ./appearance.nix # theme, fonts, icons, wallpaper
    ./shell.nix # dock favorites, app folders, search
    ./windows.nix # window manager behaviour
    ./keybindings.nix # all shortcuts, incl. custom ones
    ./input.nix # keyboard layout, mouse, touchpad
    ./system.nix # power, privacy, night light, file chooser
    ./extensions # extension list + per-extension settings
  ];
}
