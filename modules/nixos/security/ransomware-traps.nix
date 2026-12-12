# Ransomware traps: hidden decoy files with tempting names in the user's
# folders. Nothing legitimate ever writes, renames or deletes them, so Falco
# treats any such change as an attack: dots-alert-watch pauses the process at
# once (SIGSTOP) and alerts. Reading them (backups, antivirus, indexing) is fine.
#
# systemd-tmpfiles (root) creates a decoy only when it is missing, and is the
# one writer the rule ignores.
{ config, lib, ... }:

let
  user = config.dotfiles.user.name;
  home = "/home/${user}";

  # Plausible names; ransomware that skips files called "canary" still hits them.
  decoys = {
    "" = ".recovery-codes.docx";
    "Documents" = ".tax-return-2025.pdf";
    "Desktop" = ".passwords-old.xlsx";
    "Downloads" = ".invoice-scan.pdf";
    "Pictures" = ".family-2019.jpg";
  };

  names = lib.attrValues decoys;
  pathOf = folder: name: if folder == "" then "${home}/${name}" else "${home}/${folder}/${name}";

  # About 8 KiB, so size filters don't skip them.
  filler = lib.concatStrings (lib.replicate 120 "Q3 budget review, account summary and notes. ");

  touches = field: lib.concatMapStringsSep " or " (n: "${field} contains \"${n}\"") names;
in
lib.mkIf config.dotfiles.security.ransomwareTraps {
  assertions = [
    {
      assertion = config.dotfiles.security.intrusionDetection;
      message = "dotfiles.security.ransomwareTraps needs dotfiles.security.intrusionDetection (Falco) to watch the decoy files.";
    }
  ];

  systemd.tmpfiles.settings.ransomware-traps = lib.mapAttrs' (
    folder: name:
    lib.nameValuePair (pathOf folder name) {
      f = {
        mode = "0644";
        inherit user;
        group = "users";
        argument = filler;
      };
    }
  ) decoys;

  services.falco.rules."50-ransomware-traps" = [
    {
      rule = config.dotfiles.internal.trapRule;
      desc = "A decoy file was written, renamed or deleted: typical of ransomware encrypting files.";
      condition = ''
        (
          (evt.type in (open, openat, openat2) and evt.is_open_write=true and fd.typechar='f' and (${touches "fd.name"}))
          or (evt.type in (rename, renameat, renameat2) and (${touches "evt.arg.oldpath"} or ${touches "evt.arg.newpath"}))
          or (evt.type in (unlink, unlinkat) and (${touches "evt.arg.path"} or ${touches "evt.arg.name"}))
        )
        and not (user.uid = 0 and proc.name startswith "systemd-tmpfile")
      '';
      output = "Decoy file changed (file=%fd.name proc=%proc.name pid=%proc.pid exe=%proc.exepath user=%user.name parent=%proc.pname)";
      priority = "CRITICAL";
      tags = [
        "ransomware"
        "pause" # dots-alert-watch pauses the process
        "local"
      ];
    }
  ];
}
