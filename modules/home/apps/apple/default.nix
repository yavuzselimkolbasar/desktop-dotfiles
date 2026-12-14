# iOS work with the simulator (dotfiles.features.apple), on top of the
# system's `dots x86sim` (modules/nixos/development):
#  - "Apple Development": one button that opens the phone's screen, VSCodium
#    and Claude Code on ~/Developer/x86sim. In the app grid and as a
#    double-click file in ~/Projects/apple.
#  - iphone-screen [PHONE]: just the phone's screen in its own window.
#  - Claude Code's "x86sim" MCP server only in the Apple folders (.mcp.json),
#    so x86Sim no longer starts with every Claude Code session.
{ lib, osConfig, pkgs, ... }:

let
  features = osConfig.dotfiles.features;
  claude = features.ai;

  iphone-screen = pkgs.writeShellApplication {
    name = "iphone-screen";
    runtimeInputs = [
      pkgs.curl
      pkgs.jq
    ];
    runtimeEnv.PAGE = ./iphone-screen.html;
    text = builtins.readFile ./iphone-screen.sh;
  };

  apple-dev = pkgs.writeShellApplication {
    name = "apple-dev";
    runtimeInputs = [ iphone-screen ];
    runtimeEnv.CLAUDE = if claude then "1" else "0";
    text = builtins.readFile ./apple-dev.sh;
  };

  # Project-scoped MCP server: Claude Code reads .mcp.json from the folder it
  # starts in and the folders above it. It asks once to approve it.
  mcp = (pkgs.formats.json { }).generate "mcp.json" {
    mcpServers.x86sim = {
      command = "dots";
      args = [
        "x86sim"
        "mcp"
      ];
    };
  };
in
lib.mkIf features.apple {
  home.packages = [
    iphone-screen
    apple-dev
  ];

  xdg.desktopEntries.apple-dev = {
    name = "Apple Development";
    comment = "iPhone screen, VSCodium and Claude Code for iOS projects";
    icon = "phone-apple-iphone";
    exec = "apple-dev";
    categories = [ "Development" ];
  };

  home.file = {
    # Double-click in Files (it asks Run or Display: see below).
    "Projects/apple/Apple Development".source = lib.getExe apple-dev;
  }
  // lib.optionalAttrs claude {
    "Developer/x86sim/.mcp.json".source = mcp;
    "Projects/apple/.mcp.json".source = mcp;
  };

  # Files runs a script you double-click only after asking (default: opens it
  # as text). Needed for the button in ~/Projects/apple.
  dconf.settings."org/gnome/nautilus/preferences".executable-text-activation = "ask";
}
