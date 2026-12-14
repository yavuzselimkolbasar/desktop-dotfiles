{
  imports = [
    ./packages.nix
    ./flatpak.nix
    ./development.nix # editor, Roblox, AI, Apple
    ./apple # one button for iOS work, phone screen window
    ./mangohud.nix
    ./steam.nix # starts in the tray at login
    ./vodka # VODKA in a sandbox (dotfiles.vodka.gameDir)
  ];
}
