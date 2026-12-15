# Roblox Studio for AI-assisted work (dotfiles.features.roblox), on top of
# the tools in ../development.nix and Studio itself (Vinegar, ../flatpak.nix):
#  - roblox-studio-mcp: Studio's built-in MCP server, started inside the
#    Vinegar sandbox so Claude Code (or any MCP client) can read and build in
#    the open place, run playtests and read the output. A game's .mcp.json
#    points at it: { "mcpServers": { "roblox-studio": { "command": "roblox-studio-mcp" } } }
#  - roblox-check: types, lint and formatting of a Rojo project in one
#    command, without Studio, for agents to run after every change.
#  - The Rojo plugin in Studio, matching the rojo command.
#  - roblox-dev: the "Roblox Development" button (Studio + the lead Claude
#    chat that runs several agents in parallel).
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
    runtimeInputs = [
      pkgs.gawk
      pkgs.iproute2 # ss: is a StudioMCP host already listening?
    ];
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

  # The "Roblox Development" button (./roblox-dev.sh). rojo, graphify, claude
  # and ptyxis come from the user's and the system's packages.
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

  # Studio reads plugins from %LOCALAPPDATA%\Roblox\Plugins, which Vinegar
  # keeps in its appdata folder.
  home.file.".var/app/${app}/data/vinegar/appdata/Roblox/Plugins/Rojo.rbxm".source = rojoPlugin;

  # How Studio looks. Vinegar has no settings for these, so they are written
  # into its Wine registry files: only while Wine isn't running (it would
  # overwrite them), and again after Vinegar recreates the prefix.
  #  - LogPixels 192: GNOME gives X11 apps (Wine is one) a framebuffer at
  #    twice the desktop's size and scales it down to each display (XWayland
  #    native scaling, sharp at 150%), so Wine draws at 2 × 96 DPI or Studio
  #    comes out half size.
  #  - ClearType with Wine's normal gamma (1400): the new prefix had
  #    grayscale smoothing with gamma 0, which made text thin and washed out.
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
