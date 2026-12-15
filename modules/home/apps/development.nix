# Developer setup, grouped by what it's for. Switch groups on or off with
# dotfiles.features.{development,roblox,ai,apple} in the host's settings.
# System parts (containers, Ollama, iPhone access) are in
# modules/nixos/development.
#
# The editor is VSCodium: VS Code built from the open-source code, without
# Microsoft's telemetry. It's installed natively rather than as a Flatpak so
# the compilers, language servers and terminals below just work inside it.
{ lib, osConfig, pkgs, ... }:

let
  features = osConfig.dotfiles.features;
  # Stable path of this user's packages (a store path would change on update).
  bin = name: "/etc/profiles/per-user/${osConfig.dotfiles.user.name}/bin/${name}";
  theme = import ../../theme.nix pkgs;
  inherit (pkgs) vscode-extensions;

  # Extensions nixpkgs doesn't carry, from Open VSX (the open-source registry),
  # pinned to a version and checksum.
  openVsx =
    {
      publisher,
      name,
      version,
      sha256,
      platform ? null,
    }:
    pkgs.vscode-utils.buildVscodeMarketplaceExtension {
      mktplcRef = { inherit publisher name version; };
      vsix = pkgs.fetchurl {
        name = "${publisher}.${name}-${version}.vsix";
        url = "https://open-vsx.org/api/${publisher}/${name}/${
          lib.optionalString (platform != null) "${platform}/"
        }${version}/file/${publisher}.${name}-${version}${
          lib.optionalString (platform != null) "@${platform}"
        }.vsix";
        inherit sha256;
      };
    };

  # agent-browser drives a Chrome. Its own `agent-browser install` downloads
  # a prebuilt Chrome, which can't run here (no nix-ld), so it is pointed at
  # the nixpkgs Chromium instead. Baked into the command, so it works in any
  # shell without logging out and back in.
  agent-browser = pkgs.symlinkJoin {
    name = "agent-browser";
    paths = [ pkgs.agent-browser ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/agent-browser \
        --set-default AGENT_BROWSER_EXECUTABLE_PATH ${lib.getExe pkgs.chromium}
    '';
  };

  # Scan a skill before installing it: `skillspector <folder | git URL>`
  # (./skillspector.sh). NVIDIA SkillSpector, pinned, run offline in Podman.
  skillspector =
    let
      rev = "c007ff84b7f66ef6984cd4e01b0cf1df81ad3e55";
    in
    pkgs.writeShellApplication {
      name = "skillspector";
      runtimeInputs = [ pkgs.git ]; # podman comes from the system
      runtimeEnv = {
        REV = builtins.substring 0 12 rev;
        SRC = pkgs.fetchFromGitHub {
          owner = "NVIDIA";
          repo = "SkillSpector";
          inherit rev;
          hash = "sha256-IKfOaJapTaRxt4nn+u89mNu4mZvfgDPrHmFH90SAxk4=";
        };
      };
      text = builtins.readFile ./skillspector.sh;
    };

  groups = {
    development = {
      packages = with pkgs; [
        gh
        lazygit
        ripgrep
        fd
        jq
        distrobox
        nil # Nix language server
        nixfmt
      ];
      extensions = with vscode-extensions; [
        jnoortheen.nix-ide
        mkhl.direnv
        editorconfig.editorconfig
        usernamehw.errorlens
        eamodio.gitlens
        redhat.vscode-yaml
        tamasfe.even-better-toml
        piousdeer.adwaita-theme
      ];
    };

    # Roblox: write code in VSCodium, Rojo syncs it into Studio live.
    # Studio itself runs through Vinegar (Flatpak, ./flatpak.nix).
    roblox = {
      packages = with pkgs; [
        rojo # sync files <-> Studio (`rojo serve`, `rojo plugin install`)
        wally # package manager
        luau
        luau-lsp
        stylua # formatter
        selene # linter
        lune # run Luau scripts outside Roblox
        darklua # code transforms and bundling
      ];
      extensions = [
        (openVsx {
          publisher = "JohnnyMorganz";
          name = "luau-lsp";
          version = "1.70.1";
          platform = "linux-x64";
          sha256 = "e878ed042cb3d26fc51f46770baa8adb3cad332fad5652c0af293f2e068a92b8";
        })
        (openVsx {
          publisher = "JohnnyMorganz";
          name = "stylua";
          version = "1.7.2";
          sha256 = "1eda514bf96a521be5f04deaa319c86ba3aa7a481f64e34e5b5f7650ac274d8e";
        })
      ];
    };

    # AI coding in the terminal and the editor. Local models come from Ollama
    # (modules/nixos/development), which Continue and OpenCode can use.
    ai = {
      # Claude Code itself comes from programs.claude-code below.
      packages = with pkgs; [
        opencode
        codex
        gemini-cli
        python3 # scripts that agent skills and workspaces run (e.g. icm-architect)
        skillspector # check a skill before installing it
        obscura # light headless browser for agents: `obscura fetch <url>`
        agent-browser # real browser agents click through (Vercel)
      ];
      extensions = with vscode-extensions; [
        anthropic.claude-code
        continue.continue
      ];
    };

    # Apple: Swift 6 for apps, packages and servers. xtool builds, signs and
    # installs iOS apps on a USB-connected iPhone without a Mac (`xtool setup`
    # once, with your Apple ID and an Xcode download).
    apple = {
      packages = with pkgs; [
        swift
        swiftPackages.swiftpm
        sourcekit-lsp
        swift-format
        xtool
        libimobiledevice # ideviceinfo, idevicepair, idevicesyslog, ...
        ideviceinstaller
        ifuse # mount an iPhone's files
      ];
      extensions = [
        (openVsx {
          publisher = "swiftlang";
          name = "swift-vscode";
          version = "2.19.20261118";
          sha256 = "e0fa5b5d5b7171d231278d47a7ba466b90be0e896207e574009b865d777441a0";
        })
        vscode-extensions.vadimcn.vscode-lldb # debugger
      ];
    };
  };

  enabled = lib.filterAttrs (name: _: features.development && features.${name}) groups;
  collect = attr: lib.concatMap (group: group.${attr}) (lib.attrValues enabled);

  # Starting settings, written once: change anything in VSCodium afterwards
  # and it sticks (a Nix-managed settings file would be read-only).
  settings = (pkgs.formats.json { }).generate "vscodium-settings.json" ({
    "workbench.colorTheme" = "Adwaita Dark";
    "window.titleBarStyle" = "custom";
    "window.commandCenter" = true;
    "editor.fontFamily" = "'${theme.fonts.mono.name}', monospace";
    "editor.fontSize" = 14;
    "terminal.integrated.fontFamily" = "'${theme.fonts.mono.name}'";
    "editor.formatOnSave" = true;
    "editor.renderLineHighlight" = "all";
    "files.autoSave" = "onFocusChange";
    "git.autofetch" = true;
    "update.mode" = "none"; # updated with the system
    "extensions.autoUpdate" = false;
    "nix.enableLanguageServer" = true;
    "nix.serverPath" = "nil";
    "nix.serverSettings".nil.formatting.command = [ "nixfmt" ];
  }
  // required);

  # The extensions' own downloaded binaries can't run on NixOS (no nix-ld):
  # they use the nixpkgs builds instead. Kept up to date in your settings file
  # even after you've changed it.
  required = lib.optionalAttrs features.roblox {
    "luau-lsp.server.path" = bin "luau-lsp";
    "stylua.styluaPath" = bin "stylua";
    "luau-lsp.sourcemap.rojoPath" = bin "rojo";
  };
  requiredFile = (pkgs.formats.json { }).generate "vscodium-required.json" required;
in
lib.mkIf features.development {
  home.packages = collect "packages";

  programs.vscode = {
    enable = true;
    package = pkgs.vscodium;
    mutableExtensionsDir = true; # extensions you add yourself stay too
    profiles.default.extensions = collect "extensions";
  };

  home.activation.vscodiumSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    ''
      settings="$HOME/.config/VSCodium/User/settings.json"
      if [ ! -e "$settings" ]; then
        run install -Dm644 ${settings} "$settings"
      fi
    ''
    # Left alone if the file has comments, which jq can't read.
    + lib.optionalString (required != { }) ''
      if [ -z "''${DRY_RUN:-}" ] \
        && merged=$(${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$settings" ${requiredFile} 2>/dev/null) \
        && [ "$merged" != "$(cat "$settings")" ]; then
        printf '%s\n' "$merged" >"$settings.tmp" && mv "$settings.tmp" "$settings"
      fi
    ''
  );

  # Claude Code. Its "x86sim" MCP server (drives the iOS Simulator) is set up
  # only in the Apple folders: ./apple.
  programs.claude-code = lib.mkIf features.ai {
    enable = true;
  };

  # Agent skills, shared by every AI tool: Claude Code reads ~/.claude/skills,
  # Codex and Gemini CLI read ~/.agents/skills. Pinned to a commit like the
  # editor extensions; read the new version before bumping the rev.
  #  Every skill here was checked with `skillspector` first.
  #  - icm-architect: lays a project out as numbered folders with small
  #    contract files, so an agent knows what to read and do at each step
  #    ("ICM this", "build me a workspace for X"). Its _tools scripts need
  #    python3 (in the ai group above).
  home.file = lib.mkIf features.ai (
    let
      icm-architect = pkgs.fetchFromGitHub {
        owner = "RinDig";
        repo = "icm-architect";
        rev = "8bc2f5610d3843b3ffa31a142effe6b6337fef3c";
        hash = "sha256-cWdUgG8R+b+eanioSQ1Ovf+i4YEwimegqGHUPC3TMkE=";
      };
    in
    {
      ".claude/skills/icm-architect".source = icm-architect;
      ".agents/skills/icm-architect".source = icm-architect;
    }
  );
  # `cd` into a project with a .envrc / flake and its tools appear.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.bash.enable = true; # lets direnv hook into the shell
}
