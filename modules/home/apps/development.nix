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

  # Claude Code. With the Apple group it also drives the iOS Simulator: the
  # "x86sim" MCP server (taps, screen as text, install, launch, logs, tests)
  # runs inside the simulator's container through `dots x86sim mcp`.
  programs.claude-code = lib.mkIf features.ai {
    enable = true;
    mcpServers = lib.mkIf features.apple {
      x86sim = {
        command = "dots";
        args = [
          "x86sim"
          "mcp"
        ];
      };
    };
  };

  # `cd` into a project with a .envrc / flake and its tools appear.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  programs.bash.enable = true; # lets direnv hook into the shell
}
