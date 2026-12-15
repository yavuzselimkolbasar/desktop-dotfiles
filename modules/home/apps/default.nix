{
  imports = [
    ./packages.nix
    ./flatpak.nix
    ./development.nix # editor, Roblox, AI, Apple
    ./apple # one button for iOS work, phone screen window
    ./roblox # Studio MCP for AI tools, roblox-check, Rojo plugin
    ./blender-mcp # AI agents drive Blender (MCP server + add-on)
    ./unirig # `unirig <model>`: auto-rig 3D models on the GPU
    ./graphify # `graphify`: codebase knowledge graph for agents
    ./mangohud.nix
    ./steam.nix # starts in the tray at login
    ./vodka # VODKA in a sandbox (dotfiles.vodka.gameDir)
  ];
}
