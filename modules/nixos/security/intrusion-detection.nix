# Falco watches system calls through its modern eBPF probe (no kernel module)
# and raises an alert when a rule matches. Alerts reach the desktop through
# dots-alert-watch (alerts.nix); `journalctl -u falco` has all of them.
#
# The stock rules cover system-level attacks (sensitive files under /etc read by
# unexpected programs, binaries run from /dev/shm, ptrace injection, log
# tampering, ...). The rules below add what malware running as your own user
# does: steal credentials, install itself to start at login, and run files it
# dropped.
{ config, lib, pkgs, ... }:

let
  user = config.dotfiles.user.name;
  home = "/home/${user}";

  quote = s: "\"${s}\"";
  inList = items: "(${lib.concatMapStringsSep ", " quote items})";
  anyOf = field: op: items: "(${lib.concatMapStringsSep " or " (i: "${field} ${op} ${quote i}") items})";

  # Programs that legitimately open each kind of secret.
  browsers = [
    "brave"
    "chrome"
    "chromium"
    "firefox"
    "epiphany"
    "WebKitNetworkPr"
    "WebKitWebProces"
  ];
  sshTools = [
    "ssh"
    "ssh-add"
    "ssh-agent"
    "ssh-keygen"
    "scp"
    "sftp"
    "git"
    "gcr-ssh-agent"
    "gnome-keyring-d"
    "seahorse"
    "termius"
    "Termius"
    "filezilla"
    "codium"
    ".codium-wrappe" # VSCodium's process name (15 characters)
  ];
  keyringTools = [
    "gnome-keyring-d"
    "seahorse"
    "gcr-prompter"
  ];

  # Root (backups, snapper) and the antivirus read everything; that's expected.
  trustedReaders = "(user.uid = 0 or user.name = clamav)";

  # A process name is easy to fake (copy python to /tmp/git, or rename itself),
  # so a trusted name only counts when the program also runs from one of these
  # places: the Nix packages that really provide it, or a Flatpak (/app, and
  # /usr inside its sandbox, which only root can write on the host).
  flatpakApps = [
    "/app/"
    "/usr/"
  ];
  trusted =
    names: places:
    "(proc.name in ${inList names} and ${anyOf "proc.exepath" "startswith" places})";
  storePaths = map (p: "${p}/");
  hm = config.home-manager.users.${user};

  browserPlaces = flatpakApps ++ storePaths [ pkgs.brave-origin ];
  sshPlaces =
    flatpakApps
    ++ storePaths (
      [
        config.programs.ssh.package
        pkgs.git
        pkgs.gnome-keyring
        pkgs.gcr_4
        pkgs.seahorse
        pkgs.filezilla
      ]
      ++ lib.optional hm.programs.vscode.enable hm.programs.vscode.package
    );
  keyringPlaces = storePaths [
    pkgs.gnome-keyring
    pkgs.gcr_4
    pkgs.seahorse
  ];
  autostartPlaces = storePaths [
    pkgs.gnome-tweaks
    config.nix.package
  ];
in
lib.mkIf config.dotfiles.security.intrusionDetection {
  # Alerts can wait a moment; games and the desktop come first.
  systemd.services.falco.serviceConfig = {
    CPUWeight = 20;
    Nice = 10;
  };

  services.falco = {
    enable = true;
    settings = {
      priority = "warning"; # notice and below are mostly noise on a desktop
      json_output = true; # read by dots-alert-watch
    };

    rules."40-userspace" = [
      {
        macro = "dots_open_read";
        condition = "(evt.type in (open, openat, openat2) and evt.is_open_read=true and fd.typechar='f' and fd.num>=0)";
      }
      {
        macro = "dots_open_write";
        condition = "(evt.type in (open, openat, openat2) and evt.is_open_write=true and fd.typechar='f' and fd.num>=0)";
      }

      # Info-stealers: browser passwords and cookies, SSH keys, the keyring.
      {
        rule = "Browser secrets read by another program";
        desc = "Saved passwords or cookies of a browser were read by a program that isn't the browser.";
        condition = ''
          dots_open_read and fd.name startswith "${home}/"
          and ${anyOf "fd.name" "contains" [ "/BraveSoftware/" "/.mozilla/firefox/" "/epiphany/" "/chromium/" ]}
          and ${anyOf "fd.name" "endswith" [ "/Login Data" "/Cookies" "/Web Data" "/logins.json" "/key4.db" "/cookies.sqlite" "/cookies.db" ]}
          and not ${trusted browsers browserPlaces}
          and not ${trustedReaders}
        '';
        output = "Browser secrets read (file=%fd.name proc=%proc.name exe=%proc.exepath pid=%proc.pid parent=%proc.pname)";
        priority = "CRITICAL";
        tags = [
          "credentials"
          "local"
        ];
      }
      {
        rule = "SSH private key read by unexpected program";
        desc = "A private SSH key was read by a program that isn't an SSH tool.";
        condition = ''
          dots_open_read and fd.name startswith "${home}/.ssh/id_" and not fd.name endswith ".pub"
          and not ${trusted sshTools sshPlaces}
          and not ${trustedReaders}
        '';
        output = "SSH key read (file=%fd.name proc=%proc.name exe=%proc.exepath pid=%proc.pid parent=%proc.pname)";
        priority = "CRITICAL";
        tags = [
          "credentials"
          "local"
        ];
      }
      {
        rule = "Keyring file read by unexpected program";
        desc = "The GNOME keyring file was read directly instead of through the keyring service.";
        condition = ''
          dots_open_read and fd.name startswith "${home}/.local/share/keyrings/"
          and not ${trusted keyringTools keyringPlaces}
          and not ${trustedReaders}
        '';
        output = "Keyring read (file=%fd.name proc=%proc.name exe=%proc.exepath pid=%proc.pid parent=%proc.pname)";
        priority = "CRITICAL";
        tags = [
          "credentials"
          "local"
        ];
      }

      # Persistence: starting itself at every login.
      {
        rule = "Login autostart created or changed";
        desc = "Something made itself start at login: autostart entry, user service, environment or shell startup file.";
        condition = ''
          dots_open_write and fd.name startswith "${home}/"
          and (${anyOf "fd.name" "startswith" [
            "${home}/.config/autostart/"
            "${home}/.config/systemd/user/"
            "${home}/.config/environment.d/"
          ]}
            or fd.name in ${inList [
              "${home}/.bashrc"
              "${home}/.bash_profile"
              "${home}/.profile"
              "${home}/.zshrc"
              "${home}/.xprofile"
              "${home}/.pam_environment"
            ]})
          and not ${trusted [ "gnome-tweaks" "nix" ] autostartPlaces}
          and not proc.name = "home-manager"
          and not user.uid = 0
        '';
        output = "Autostart changed (file=%fd.name proc=%proc.name exe=%proc.exepath pid=%proc.pid parent=%proc.pname)";
        priority = "WARNING";
        tags = [
          "persistence"
          "local"
        ];
      }

      # Dropped payloads: running a file from a download or temp folder.
      {
        rule = "Program run from Downloads or a temp folder";
        desc = "A file in Downloads, /tmp, /var/tmp or /dev/shm was executed: typical of a dropped payload (or a downloaded AppImage run directly).";
        condition = ''
          evt.type in (execve, execveat) and evt.dir=<
          and (${anyOf "proc.exepath" "startswith" [
            "${home}/Downloads/"
            "/tmp/"
            "/var/tmp/"
            "/dev/shm/"
          ]})
          and not (proc.exepath startswith "/tmp/appimage_extracted_" and container.id != host)
          and not user.name startswith "nixbld"
        '';
        output = "Program run from a download or temp folder (exe=%proc.exepath cmdline=%proc.cmdline user=%user.name parent=%proc.pname pid=%proc.pid)";
        priority = "WARNING";
        tags = [
          "execution"
          "local"
        ];
      }
    ];
  };
}
