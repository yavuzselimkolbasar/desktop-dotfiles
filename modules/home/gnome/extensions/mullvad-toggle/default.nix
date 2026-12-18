# Extension: Mullvad toggle
{
  lib,
  pkgs,
  mullvad,
}:

let
  uuid = "mullvad-toggle@desktop-dotfiles";
  metadata = {
    inherit uuid;
    name = "Mullvad toggle";
    description = "A Mullvad VPN switch in the quick settings.";
    shell-version = [ (lib.versions.major pkgs.gnome-shell.version) ];
  };
in
pkgs.runCommand "gnome-shell-extension-mullvad-toggle"
  {
    passthru.extensionUuid = uuid;
  }
  ''
    dir=$out/share/gnome-shell/extensions/${uuid}
    mkdir -p $dir
    substitute ${./extension.js} $dir/extension.js \
      --replace-fail "@mullvad@" "${lib.getExe' mullvad "mullvad"}"
    cp ${pkgs.writeText "metadata.json" (builtins.toJSON metadata)} $dir/metadata.json
  ''
