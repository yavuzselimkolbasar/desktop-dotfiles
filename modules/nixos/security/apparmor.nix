# Security: AppArmor
{ config, lib, ... }:

lib.mkIf config.dotfiles.security.apparmor {
  security.apparmor.enable = true;
}
