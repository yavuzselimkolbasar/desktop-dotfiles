# Security: app firewall
{
  config,
  lib,
  pkgs,
  ...
}:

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
  vodkaNet = import ../../home/apps/vodka/net.nix { inherit pkgs; };
  vodkaPasta = {
    type = "regexp";
    operand = "process.path";
    sensitive = false;
    data = "^${lib.escapeRegex "${vodkaNet}/bin/pasta"}(\\.avx2)?$";
  };
in
lib.mkIf sec.appFirewall {
  services.opensnitch = {
    enable = true;
    settings = {
      DefaultAction = "deny";
      DefaultDuration = "once";
      InterceptUnknown = false;
      ProcMonitorMethod = "proc";
      Firewall = "nftables";
      LogLevel = 2;
      Rules.EnableChecksums = true;
    };

    rules = {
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
      "003-flatpak" = allowPath "003-flatpak" "${config.services.flatpak.package}/bin/.flatpak-wrapped";
    }
    // lib.optionalAttrs sec.antivirus.enable {
      "004-clamav" = allowPath "004-clamav" "${config.services.clamav.package}/bin/freshclam";
    }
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
              "^${lib.escapeRegex home}/\\.local/share/Steam/"
              "^(/mnt|/media|/run/media/${lib.escapeRegex user})/.+/steamapps/common/"
            ]
            ++ map (
              p: "^${lib.escapeRegex (toString (lib.getOutput "steamcompattool" p))}/"
            ) config.programs.steam.extraCompatPackages
          );
        };
      };
    }
    // lib.optionalAttrs (config.dotfiles.features.gaming && config.dotfiles.features.streaming) (
      let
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
          data = "^(10\\.|192\\.168\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|fe80:|f[cd][0-9a-f]{2}:)";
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
    // {
      "008-spotify" = allowPath "008-spotify" "${pkgs.spotify}/share/spotify/.spotify-wrapped";
    }
    // {
      "011-spotifast" = allowPath "011-spotifast" "${pkgs.spotifast}/bin/.spotifast-wrapped";
      "015-soloist" = {
        name = "015-soloist";
        enabled = true;
        action = "allow";
        duration = "always";
        operator = {
          type = "list";
          operand = "list";
          sensitive = false;
          list = [
            {
              type = "regexp";
              operand = "process.path";
              sensitive = false;
              data = "^${lib.escapeRegex home}/\\.local/state/spotifast/soloist/builds/[0-9a-f]{64}/soloist$";
            }
            {
              type = "regexp";
              operand = "dest.host";
              sensitive = false;
              data = "(^|\\.)(spotify\\.com|spotifycdn\\.com|scdn\\.co|spotify\\.net)$";
            }
          ];
        };
      };
    }
    # VODKA sandbox: Mullvad only
    // lib.optionalAttrs (config.dotfiles.vodka.network == "mullvad") {
      "012-vodka-vpn" = {
        name = "012-vodka-vpn";
        enabled = true;
        action = "allow";
        duration = "always";
        precedence = true;
        operator = {
          type = "list";
          operand = "list";
          sensitive = false;
          list = [
            vodkaPasta
            {
              type = "simple";
              operand = "protocol";
              sensitive = false;
              data = "udp";
            }
            {
              type = "simple";
              operand = "dest.port";
              sensitive = false;
              data = "51820";
            }
          ];
        };
      };
      "013-vodka-block" = {
        name = "013-vodka-block";
        enabled = true;
        action = "deny";
        duration = "always";
        operator = vodkaPasta;
      };
      "014-vodka-vpn-setup" = {
        name = "014-vodka-vpn-setup";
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
              data = "${pkgs.curl.bin}/bin/curl";
            }
            {
              type = "simple";
              operand = "dest.host";
              sensitive = false;
              data = "api.mullvad.net";
            }
          ];
        };
      };
    }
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
