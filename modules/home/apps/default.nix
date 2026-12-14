{
  imports = [
    ./packages.nix
    ./flatpak.nix
    ./development.nix # editor, Roblox, AI, Apple
    ./mangohud.nix
    ./steam.nix # starts in the tray at login
  ];
}
