# Credential honeypots: fake secrets in the places info-stealers search first
# (cloud keys, SSH keys, crypto wallets, saved git tokens). Nothing on this
# system uses them, so any program that opens one is treated as malware:
# dots-alert-watch pauses it (SIGSTOP) and alerts, like the ransomware traps.
#
# The values are fake, derived from the hostname so each machine differs.
# SSH and git never read them: the key has a non-default name and no .pub
# (so the GNOME keyring doesn't load it), and no git credential helper is set.
{ config, lib, pkgs, ... }:

let
  user = config.dotfiles.user.name;
  home = "/home/${user}";
  host = config.networking.hostName;

  fake = purpose: len: builtins.substring 0 len (builtins.hashString "sha512" "dots-honeypot-${host}-${purpose}");
  upper = purpose: len: lib.toUpper (fake purpose len);

  decoys = {
    "${home}/.aws/credentials" = ''
      [default]
      aws_access_key_id = AKIA${upper "aws-id" 16}
      aws_secret_access_key = ${fake "aws-secret" 40}
      region = eu-central-1
    '';

    "${home}/.ssh/github_deploy_key" = ''
      -----BEGIN OPENSSH PRIVATE KEY-----
      b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
      ${fake "ssh-1" 70}
      ${fake "ssh-2" 70}
      ${fake "ssh-3" 64}
      -----END OPENSSH PRIVATE KEY-----
    '';

    "${home}/.electrum/wallets/default_wallet" = builtins.toJSON {
      wallet_type = "standard";
      seed_version = 53;
      keystore = {
        type = "bip32";
        xprv = "xprv9s21ZrQH143K${fake "wallet" 95}";
      };
    };

    "${home}/.git-credentials" = ''
      https://${user}:ghp_${fake "github" 36}@github.com
    '';
  };

  dirs = {
    "${home}/.aws" = "0700";
    "${home}/.ssh" = "0700";
    "${home}/.electrum" = "0700";
    "${home}/.electrum/wallets" = "0700";
  };

  quote = s: "\"${s}\"";
  touches = field: lib.concatMapStringsSep " or " (path: "${field} = ${quote path}") (lib.attrNames decoys);

  # Programs that list folders, index files or scan them without being
  # malware. Matched by where they run from (their Nix package), since a
  # process name is easy to fake.
  allowed = [
    pkgs.nautilus
    config.services.gvfs.package
    pkgs.localsearch # GNOME's file indexer
    pkgs.tinysparql # its database (formerly tracker)
    pkgs.glycin-loaders # sandboxed image loaders used for thumbnails
    config.services.clamav.package # `dots scan` (clamdscan opens the files itself)
  ];
in
lib.mkIf config.dotfiles.security.honeypots {
  assertions = [
    {
      assertion = config.dotfiles.security.intrusionDetection;
      message = "dotfiles.security.honeypots needs dotfiles.security.intrusionDetection (Falco) to watch the decoy secrets.";
    }
  ];

  systemd.tmpfiles.settings.honeypots =
    lib.mapAttrs (_: mode: {
      d = {
        inherit mode user;
        group = "users";
      };
    }) dirs
    // lib.mapAttrs (_: content: {
      f = {
        mode = "0600";
        inherit user;
        group = "users";
        argument = content; # NixOS escapes line breaks for tmpfiles
      };
    }) decoys;

  services.falco.rules."55-honeypots" = [
    {
      rule = "Credential honeypot touched";
      desc = "A fake secret that nothing on this system uses was opened: typical of an info-stealer.";
      condition = ''
        evt.type in (open, openat, openat2) and fd.typechar='f' and fd.num>=0 and (${touches "fd.name"})
        and not (user.uid = 0 or user.name = clamav)
        and not (${lib.concatMapStringsSep " or " (p: "proc.exepath startswith ${quote "${p}/"}") allowed})
      '';
      output = "Honeypot secret touched (file=%fd.name proc=%proc.name pid=%proc.pid exe=%proc.exepath cmdline=%proc.cmdline user=%user.name parent=%proc.pname)";
      priority = "CRITICAL";
      tags = [
        "credentials"
        "pause"
        "local"
      ];
    }
  ];
}
