# OpenSnitch: an outbound application firewall. The first time a program
# connects somewhere, a dialog asks whether to allow it (the tray app is
# started by Home Manager, modules/home/security.nix). Without an answer, or
# before login, the connection is denied, except for the system services
# allowed below.
#
# Rules match the program's exact Nix store path, so a lookalike binary can't
# borrow them; NixOS rewrites them on every rebuild. Rules you create from the
# prompt also record the program's checksum, so a Flatpak or container
# program at the same path can't borrow them either. Steam is the exception:
# its folders are allowed as a whole, for Game Mode (005-steam).
{ config, lib, pkgs, ... }:

let
  sec = config.dotfiles.security;

  allowPath = name: path: {
    inherit name;
    enabled = true;
    action = "allow";
    duration = "always";
    operator = {
      type = "simple";
      operand = "process.path";
      sensitive = false;
      data = path;
    };
  };

  systemd = config.systemd.package;
  user = config.dotfiles.user.name;
  home = "/home/${user}";
in
lib.mkIf sec.appFirewall {
  services.opensnitch = {
    enable = true;
    settings = {
      DefaultAction = "deny";
      DefaultDuration = "once";
      InterceptUnknown = false;
      # `proc` works with every kernel. `ebpf` would need a module compiled
      # for the CachyOS kernel on each kernel update.
      ProcMonitorMethod = "proc";
      Firewall = "nftables";
      LogLevel = 2;
      Rules.EnableChecksums = true;
    };

    rules = {
      # Programs running as root can already change these rules.
      "000-root" = {
        name = "000-root";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "simple";
          operand = "user.id";
          sensitive = false;
          data = "0";
        };
      };
      "001-dns" = allowPath "001-dns" "${systemd}/lib/systemd/systemd-resolved";
      "002-time" = allowPath "002-time" "${systemd}/lib/systemd/systemd-timesyncd";
      # bin/flatpak is a wrapper script; the program that connects is .flatpak-wrapped.
      "003-flatpak" = allowPath "003-flatpak" "${config.services.flatpak.package}/bin/.flatpak-wrapped";
    }
    // lib.optionalAttrs sec.antivirus.enable {
      "004-clamav" = allowPath "004-clamav" "${config.services.clamav.package}/bin/freshclam";
    }
    # Steam, its games and Proton always get network: in Game Mode there is no
    # desktop to show the prompt, and a game would just fail to connect.
    # Anything else (other launchers, tools) still asks.
    // lib.optionalAttrs config.dotfiles.features.gaming {
      "005-steam" = {
        name = "005-steam";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "regexp";
          operand = "process.path";
          sensitive = false;
          data = lib.concatStringsSep "|" (
            [
              "^${lib.escapeRegex home}/\\.local/share/Steam/" # Steam, its runtime, Valve's Proton, games
              "^(/mnt|/media|/run/media/${lib.escapeRegex user})/.+/steamapps/common/" # games in Steam libraries on other drives
            ]
            # Proton-GE and other tools from programs.steam.extraCompatPackages,
            # by their exact store path.
            ++ map (
              p: "^${lib.escapeRegex (toString (lib.getOutput "steamcompattool" p))}/"
            ) config.programs.steam.extraCompatPackages
          );
        };
      };
    }
    # Sunshine sends the stream to Moonlight devices on home and private
    # networks, and over Tailscale; Game Mode has no prompt to ask.
    // lib.optionalAttrs (config.dotfiles.features.gaming && config.dotfiles.features.streaming) (
      let
        # The program that connects: bin/sunshine is a wrapper script that runs it.
        sunshine = {
          type = "simple";
          operand = "process.path";
          sensitive = false;
          data = "${config.services.sunshine.package}/bin/.sunshine-wrapped";
        };
        sunshineTo = name: destination: {
          inherit name;
          enabled = true;
          action = "allow";
          duration = "always";
          operator = {
            type = "list";
            operand = "list";
            sensitive = false;
            list = [
              sunshine
              destination
            ];
          };
        };
      in
      {
        "006-sunshine" = sunshineTo "006-sunshine" {
          type = "regexp";
          operand = "dest.ip";
          sensitive = false;
          data = "^(10\\.|192\\.168\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|fe80:|f[cd][0-9a-f]{2}:)"; # private and link-local
        };
      }
      // lib.optionalAttrs config.dotfiles.network.tailscale {
        "007-sunshine-tailscale" = sunshineTo "007-sunshine-tailscale" {
          type = "simple";
          operand = "iface.out";
          sensitive = false;
          data = "tailscale0";
        };
      }
    )
    # Spotify (modules/home/apps/packages.nix). The program that connects is
    # share/spotify/.spotify-wrapped; bin/spotify only starts it.
    // {
      "008-spotify" = allowPath "008-spotify" "${pkgs.spotify}/share/spotify/.spotify-wrapped";
    }
    # Vakt-i Salah (modules/home/apps/vaktisalah) fetches prayer times from the
    # Diyanet times service, and nowhere else. bin/vaktisalah-gtk-rs is a
    # wrapper; the program that connects is bin/.vaktisalah-gtk-rs-wrapped.
    // {
      "009-vaktisalah" = {
        name = "009-vaktisalah";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "list";
          operand = "list";
          sensitive = false;
          list = [
            {
              type = "simple";
              operand = "process.path";
              sensitive = false;
              data = "${pkgs.callPackage ../../home/apps/vaktisalah { }}/bin/.vaktisalah-gtk-rs-wrapped";
            }
            {
              type = "simple";
              operand = "dest.host";
              sensitive = false;
              data = "ezanvakti.emushaf.net";
            }
          ];
        };
      };
    }
    # Roblox Studio (dotfiles.features.roblox) runs in Vinegar's own Wine
    # build, which Vinegar downloads into its data folder (kombucha-<date>).
    # Every Wine process (Studio, wineserver, StudioMCP) runs from there. A
    # prompt that goes unanswered while the splash screen is up denies Studio,
    # which then hangs on the splash forever: login and settings never load.
    # Like Steam, the folder is allowed as a whole, since it changes with each
    # Wine update.
    // lib.optionalAttrs (config.dotfiles.features.development && config.dotfiles.features.roblox) {
      "010-vinegar" = {
        name = "010-vinegar";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "regexp";
          operand = "process.path";
          sensitive = false;
          data = "^${lib.escapeRegex home}/\\.var/app/org\\.vinegarhq\\.Vinegar/data/vinegar/kombucha-[0-9]+/";
        };
      };
    };
  };
}
