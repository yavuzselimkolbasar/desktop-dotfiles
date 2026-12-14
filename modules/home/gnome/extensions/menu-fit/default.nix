# A small extension of our own that keeps the start menu (ArcMenu) as wide as
# the taskbar icon row next to it, a little wider; the code is in extension.js.
{ lib, pkgs }:

let
  uuid = "menu-fit@desktop-dotfiles";
  metadata = {
    inherit uuid;
    name = "Menu fit";
    description = "Keeps the ArcMenu as wide as the taskbar icons, plus a little.";
    shell-version = [ (lib.versions.major pkgs.gnome-shell.version) ];
  };
in
pkgs.runCommand "gnome-shell-extension-menu-fit"
  {
    passthru.extensionUuid = uuid;
  }
  ''
    dir=$out/share/gnome-shell/extensions/${uuid}
    mkdir -p $dir
    cp ${./extension.js} $dir/extension.js
    cp ${pkgs.writeText "metadata.json" (builtins.toJSON metadata)} $dir/metadata.json
  ''
