# Roblox development
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  features = osConfig.dotfiles.features;
  app = "org.vinegarhq.Vinegar";
  data = "$HOME/.var/app/${app}/data/vinegar";

  robloxTypes = pkgs.fetchurl {
    name = "roblox-globalTypes.d.luau";
    url = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.69.0/scripts/globalTypes.PluginSecurity.d.luau";
    hash = "sha256-DHUnsu3AOvdy6r9D/mJi7h+385+HBbpC83Yzr0MR35Y=";
  };

  rojoPlugin = pkgs.fetchurl {
    name = "Rojo.rbxm";
    url = "https://github.com/rojo-rbx/rojo/releases/download/v7.7.1/Rojo.rbxm";
    hash = "sha256-UKjYPbh96rTWX9YQDrdDlt4jI1WxronGQQNdAsSdtvQ=";
  };

  roblox-studio-mcp = pkgs.writeShellApplication {
    name = "roblox-studio-mcp";
    runtimeInputs = [
      pkgs.gawk
      pkgs.iproute2
    ];
    runtimeEnv.APP = app;
    text = ''
      DATA="${data}"
    ''
    + builtins.readFile ./roblox-studio-mcp.sh;
  };

  roblox-check = pkgs.writeShellApplication {
    name = "roblox-check";
    runtimeInputs = with pkgs; [
      jq
      rojo
      luau-lsp
      selene
      stylua
    ];
    runtimeEnv.DEFS = robloxTypes;
    text = builtins.readFile ./roblox-check.sh;
  };

  roblox-dev = pkgs.writeShellApplication {
    name = "roblox-dev";
    runtimeInputs = [ pkgs.iproute2 ];
    text = builtins.readFile ./roblox-dev.sh;
  };
in
lib.mkIf (features.development && features.roblox) {
  home.packages = [
    roblox-check
  ]
  ++ lib.optionals features.ai [
    roblox-studio-mcp
    roblox-dev
  ];

  xdg.desktopEntries.roblox-dev = lib.mkIf features.ai {
    name = "Roblox Development";
    comment = "Roblox Studio, the lead Claude Code chat (several agents in parallel), Obsidian and Blender";
    icon = "org.vinegarhq.Vinegar.studio";
    exec = "roblox-dev";
    categories = [ "Development" ];
  };

  home.file.".var/app/${app}/data/vinegar/appdata/Roblox/Plugins/Rojo.rbxm".source = rojoPlugin;

  home.activation.vinegarDisplay =
    let
      values = {
        LogPixels = "dword:000000c0";
        FontSmoothing = ''"2"'';
        FontSmoothingType = "dword:00000002";
        FontSmoothingGamma = "dword:00000578";
      };
      sedArgs = lib.concatMapStringsSep " " (
        name: "-e ${lib.escapeShellArg "s/^\"${name}\"=.*$/\"${name}\"=${values.${name}}/"}"
      ) (lib.attrNames values);
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      prefix="$HOME/.var/app/${app}/data/vinegar/prefixes/studio"
      if [ -e "$prefix/user.reg" ] && ! ${pkgs.procps}/bin/pgrep -u "$USER" -f "${app}/data/vinegar/kombucha" >/dev/null; then
        for reg in "$prefix/system.reg" "$prefix/user.reg"; do
          new=$(${pkgs.gnused}/bin/sed ${sedArgs} "$reg")
          if [ "$new" != "$(cat "$reg")" ]; then
            if [ -z "''${DRY_RUN:-}" ]; then printf '%s\n' "$new" >"$reg"; fi
          fi
        done
      fi
    '';
}
