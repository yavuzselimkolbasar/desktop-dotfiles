# AppArmor as a Linux security module. NixOS loads the profiles that its own
# modules ship; programs without a profile run unconfined, as before.
# Desktop apps are confined by Flatpak's bubblewrap sandbox instead
# (modules/home/apps/flatpak.nix), which works the same on every distro.
{ config, lib, ... }:

lib.mkIf config.dotfiles.security.apparmor {
  security.apparmor.enable = true;
}
