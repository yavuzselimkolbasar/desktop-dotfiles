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

  # No root password: administration goes through sudo.
  users.users.root.hashedPassword = "!";
}
