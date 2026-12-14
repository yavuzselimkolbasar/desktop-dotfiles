# A small extension of our own that opens chosen apps at a fixed place
# (dotfiles.desktop.windowPlacement); the code is in extension.js. Built here
# for the installed GNOME, with the rules as a JSON file next to the code.
{ lib, pkgs, rules }:

let
  uuid = "window-placement@desktop-dotfiles";
  metadata = {
    inherit uuid;
    name = "Window placement";
    description = "Opens chosen apps at a fixed place on a fixed monitor.";
    shell-version = [ (lib.versions.major pkgs.gnome-shell.version) ];
  };
in
pkgs.runCommand "gnome-shell-extension-window-placement"
  {
    passthru.extensionUuid = uuid;
  }
  ''
    dir=$out/share/gnome-shell/extensions/${uuid}
    mkdir -p $dir
    cp ${./extension.js} $dir/extension.js
    cp ${pkgs.writeText "metadata.json" (builtins.toJSON metadata)} $dir/metadata.json
    cp ${pkgs.writeText "rules.json" (builtins.toJSON rules)} $dir/rules.json
  ''
