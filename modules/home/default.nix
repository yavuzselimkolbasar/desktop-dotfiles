# Home Manager entry point for the main user. Machine settings are read from
# the NixOS options through `osConfig.dotfiles`.
{ osConfig, ... }:

{
  imports = [
    ./apps # nix packages, flatpaks, mangohud
    ./gnome # shell, appearance, keybindings, extensions
  ];

  home.username = osConfig.dotfiles.user.name;
  home.homeDirectory = "/home/${osConfig.dotfiles.user.name}";
  home.stateVersion = osConfig.system.stateVersion;
}
