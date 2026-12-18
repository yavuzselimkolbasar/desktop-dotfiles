# Extension: window placement
{
  lib,
  pkgs,
  rules,
}:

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
