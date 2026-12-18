# Login screen
{ lib, pkgs }:

let
  uuid = "login-screen@desktop-dotfiles";
  metadata = {
    inherit uuid;
    name = "Login screen";
    description = "Picks the only user right away and shows the wallpaper on the login screen.";
    shell-version = [ (lib.versions.major pkgs.gnome-shell.version) ];
    session-modes = [ "gdm" ];
  };
in
pkgs.runCommand "gnome-shell-extension-login-screen"
  {
    passthru.extensionUuid = uuid;
  }
  ''
    dir=$out/share/gnome-shell/extensions/${uuid}
    mkdir -p $dir
    cp ${./extension.js} $dir/extension.js
    cp ${pkgs.writeText "metadata.json" (builtins.toJSON metadata)} $dir/metadata.json
  ''
