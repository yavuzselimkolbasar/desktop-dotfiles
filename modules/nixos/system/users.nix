# Users
{ config, ... }:

let
  user = config.dotfiles.user;
in
{
  users.users.${user.name} = {
    isNormalUser = true;
    description = user.fullName;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
  };

  users.users.root.hashedPassword = "!";
}
