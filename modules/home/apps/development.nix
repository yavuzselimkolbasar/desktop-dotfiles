# Development tools
{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  features = osConfig.dotfiles.features;
  bin = name: "/etc/profiles/per-user/${osConfig.dotfiles.user.name}/bin/${name}";
  theme = import ../../theme.nix pkgs;
  inherit (pkgs) vscode-extensions;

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

  agent-browser = pkgs.symlinkJoin {
    name = "agent-browser";
    paths = [ pkgs.agent-browser ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/agent-browser \
        --set-default AGENT_BROWSER_EXECUTABLE_PATH ${lib.getExe pkgs.chromium}
    '';
  };

  skillspector =
    let
      rev = "c007ff84b7f66ef6984cd4e01b0cf1df81ad3e55";
    in
    pkgs.writeShellApplication {
      name = "skillspector";
      runtimeInputs = [ pkgs.git ];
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
        nil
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

    roblox = {
      packages = with pkgs; [
        rojo
        wally
        luau
        luau-lsp
        stylua
        selene
        lune
        darklua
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

    ai = {
      packages = with pkgs; [
        opencode
        codex
        gemini-cli
        python3
        skillspector
        obscura
        agent-browser
      ];
      extensions = with vscode-extensions; [
        anthropic.claude-code
        continue.continue
      ];
    };

    apple = {
      packages = with pkgs; [
        swift
        swiftPackages.swiftpm
        sourcekit-lsp
        swift-format
        xtool
        libimobiledevice
        ideviceinstaller
        ifuse
      ];
      extensions = [
        (openVsx {
          publisher = "swiftlang";
          name = "swift-vscode";
          version = "2.19.20261118";
          sha256 = "e0fa5b5d5b7171d231278d47a7ba466b90be0e896207e574009b865d777441a0";
        })
        vscode-extensions.vadimcn.vscode-lldb
      ];
    };
  };

  enabled = lib.filterAttrs (name: _: features.development && features.${name}) groups;
  collect = attr: lib.concatMap (group: group.${attr}) (lib.attrValues enabled);

  settings = (pkgs.formats.json { }).generate "vscodium-settings.json" (
    {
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
      "update.mode" = "none";
      "extensions.autoUpdate" = false;
      "nix.enableLanguageServer" = true;
      "nix.serverPath" = "nil";
      "nix.serverSettings".nil.formatting.command = [ "nixfmt" ];
    }
    // required
  );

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
    mutableExtensionsDir = true;
    profiles.default.extensions = collect "extensions";
  };

  home.activation.vscodiumSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    ''
      settings="$HOME/.config/VSCodium/User/settings.json"
      if [ ! -e "$settings" ]; then
        run install -Dm644 ${settings} "$settings"
      fi
    ''
    + lib.optionalString (required != { }) ''
      if [ -z "''${DRY_RUN:-}" ] \
        && merged=$(${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$settings" ${requiredFile} 2>/dev/null) \
        && [ "$merged" != "$(cat "$settings")" ]; then
        printf '%s\n' "$merged" >"$settings.tmp" && mv "$settings.tmp" "$settings"
      fi
    ''
  );

  programs.claude-code = lib.mkIf features.ai {
    enable = true;
  };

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
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.bash.enable = true;
}
