# Apple development
{
  lib,
  osConfig,
  pkgs,
  ...
}:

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
    "Projects/apple/Apple Development".source = lib.getExe apple-dev;
  }
  // lib.optionalAttrs claude {
    "Developer/x86sim/.mcp.json".source = mcp;
    "Projects/apple/.mcp.json".source = mcp;
  };

  dconf.settings."org/gnome/nautilus/preferences".executable-text-activation = "ask";
}
