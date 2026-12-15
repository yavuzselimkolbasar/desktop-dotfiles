# Roblox Studio for AI-assisted work (dotfiles.features.roblox), on top of
# the tools in ../development.nix and Studio itself (Vinegar, ../flatpak.nix):
#  - roblox-studio-mcp: Studio's built-in MCP server, started inside the
#    Vinegar sandbox so Claude Code (or any MCP client) can read and build in
#    the open place, run playtests and read the output. A game's .mcp.json
#    points at it: { "mcpServers": { "roblox-studio": { "command": "roblox-studio-mcp" } } }
#  - roblox-check: types, lint and formatting of a Rojo project in one
#    command, without Studio, for agents to run after every change.
#  - The Rojo plugin in Studio, matching the rojo command.
{ lib, osConfig, pkgs, ... }:

let
  features = osConfig.dotfiles.features;
  app = "org.vinegarhq.Vinegar";
  # Vinegar's data folder as seen from outside its sandbox.
  data = "$HOME/.var/app/${app}/data/vinegar";

  # Roblox's API as Luau types, from the luau-lsp release in nixpkgs'
  # version range (the editor extension downloads the same file itself).
  # PluginSecurity: what game scripts and plugins can use.
  robloxTypes = pkgs.fetchurl {
    name = "roblox-globalTypes.d.luau";
    url = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.69.0/scripts/globalTypes.PluginSecurity.d.luau";
    hash = "sha256-DHUnsu3AOvdy6r9D/mJi7h+385+HBbpC83Yzr0MR35Y=";
  };

  # The Studio half of Rojo. `rojo plugin install` can't find Studio's
  # folder under Wine, so the plugin from the matching release is placed there.
  rojoPlugin = pkgs.fetchurl {
    name = "Rojo.rbxm";
    url = "https://github.com/rojo-rbx/rojo/releases/download/v7.7.1/Rojo.rbxm";
    hash = "sha256-UKjYPbh96rTWX9YQDrdDlt4jI1WxronGQQNdAsSdtvQ=";
  };

  roblox-studio-mcp = pkgs.writeShellApplication {
    name = "roblox-studio-mcp";
    runtimeInputs = [ pkgs.gawk ];
    # flatpak itself comes from the system (services.flatpak).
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
in
lib.mkIf (features.development && features.roblox) {
  home.packages = [ roblox-check ] ++ lib.optional features.ai roblox-studio-mcp;

  # Studio reads plugins from %LOCALAPPDATA%\Roblox\Plugins, which Vinegar
  # keeps in its appdata folder.
  home.file.".var/app/${app}/data/vinegar/appdata/Roblox/Plugins/Rojo.rbxm".source = rojoPlugin;
}
