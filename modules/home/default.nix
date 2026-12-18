# Home Manager
{ osConfig, ... }:

{
  imports = [
    ./apps
    ./gnome
    ./security.nix
  ];

  home.username = osConfig.dotfiles.user.name;
  home.homeDirectory = "/home/${osConfig.dotfiles.user.name}";
  home.stateVersion = osConfig.system.stateVersion;
}
