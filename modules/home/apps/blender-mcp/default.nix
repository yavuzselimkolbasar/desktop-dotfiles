# Blender MCP
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  py = pkgs.python3Packages;
  rev = "c1f669ad7766e6b7625f4a9d42d9b923e0c5ed3f";
  src = pkgs.fetchFromGitHub {
    owner = "ahujasid";
    repo = "mcp-for-blender";
    inherit rev;
    hash = "sha256-9UE782Oio/Sg9vC5rWASHYydE4YHeOr1oueX1rRJVMA=";
  };

  mcp1 = py.mcp.overridePythonAttrs (old: {
    version = "1.30.0";
    src = pkgs.fetchFromGitHub {
      owner = "modelcontextprotocol";
      repo = "python-sdk";
      tag = "v1.30.0";
      hash = "sha256-EkmTqsK+vBJcURuwFkhtNJMFgtzgw/7Cd+Fpav4P/ko=";
    };
    dependencies = old.dependencies ++ [
      py.httpx-sse
      py.pydantic-settings
    ];
    doCheck = false;
    pythonImportsCheck = [ "mcp.server.fastmcp" ];
  });

  server = py.buildPythonApplication {
    pname = "mcp-for-blender";
    version = "2.6.6";
    pyproject = true;
    inherit src;
    build-system = [
      py.setuptools
      py.wheel
    ];
    dependencies = [
      mcp1
      py.httpx
    ];
    doCheck = false;
  };

  blender-mcp = pkgs.writeShellApplication {
    name = "blender-mcp";
    runtimeEnv = {
      DISABLE_TELEMETRY = "true";
      BLENDER_MCP_DISABLE_TELEMETRY = "true";
    };
    text = ''exec ${server}/bin/mcp-for-blender "$@"'';
  };

  scripts = ".var/app/org.blender.Blender/data/scripts";
in
lib.mkIf osConfig.dotfiles.features.ai {
  home.packages = [ blender-mcp ];

  home.file = {
    "${scripts}/addons/blender_mcp.py".source = "${src}/src/blender_mcp/bundled/addon.py";
    "${scripts}/startup/enable_blender_mcp.py".source = ./enable_blender_mcp.py;
  };
}
