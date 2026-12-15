# MCP for Blender (https://github.com/ahujasid/mcp-for-blender, GPL-3.0):
# lets AI agents drive Blender: read the scene, run Python in it, take a look
# at the viewport, import assets. Two halves, both from one pinned commit that
# passed a SkillSpector scan and a read-through:
#  - the `blender-mcp` command, the MCP server an agent starts (a game
#    project's .mcp.json etc. points at it);
#  - the Blender add-on it talks to (localhost:9876), enabled at every start.
# Telemetry and "trajectory" uploads (what the agent did, to the author's
# database) are opt-in upstream; they are switched off here for good.
# The online asset integrations (Poly Haven, Sketchfab, Hyper3D) stay off
# unless turned on in the add-on's panel.
{ lib, osConfig, pkgs, ... }:

let
  py = pkgs.python3Packages;
  rev = "c1f669ad7766e6b7625f4a9d42d9b923e0c5ed3f";
  src = pkgs.fetchFromGitHub {
    owner = "ahujasid";
    repo = "mcp-for-blender";
    inherit rev;
    hash = "sha256-9UE782Oio/Sg9vC5rWASHYydE4YHeOr1oueX1rRJVMA=";
  };

  # The server is written for the MCP Python SDK 1.x; nixpkgs has 2.x, which
  # renamed the API it uses.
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

  # Blender's own user scripts folder is per version (5.3/scripts) and the
  # Flatpak updates itself, so Blender gets this fixed one instead
  # (BLENDER_USER_SCRIPTS, ./../flatpak.nix). Inside the sandbox it is the
  # same path.
  scripts = ".var/app/org.blender.Blender/data/scripts";
in
lib.mkIf osConfig.dotfiles.features.ai {
  home.packages = [ blender-mcp ];

  home.file = {
    # The add-on copy bundled with the server, so both speak the same protocol.
    "${scripts}/addons/blender_mcp.py".source = "${src}/src/blender_mcp/bundled/addon.py";
    "${scripts}/startup/enable_blender_mcp.py".source = ./enable_blender_mcp.py;
  };
}
