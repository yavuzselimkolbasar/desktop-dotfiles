# Only inside a Hyper-V virtual machine (the installer's hardware detection
# sets virtualisation.hypervGuest): an SSH server, so the VM can be used from
# Windows Terminal with copy and paste both ways. Hyper-V's own shared
# clipboard needs an RDP "enhanced session", which GNOME (Wayland only) has no
# simple way to offer. Real hardware never gets this.
{ config, lib, ... }:

let
  user = config.dotfiles.user.name;
  privateV4 = "{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 }";
in
lib.mkIf config.virtualisation.hypervGuest.enable {
  services.openssh = {
    enable = true;
    openFirewall = false; # private networks only, below (Hyper-V's switch is one)
    settings = {
      AllowUsers = [ user ];
      PermitRootLogin = "no";
      PasswordAuthentication = true; # your login password; there is no key on a fresh VM
      KbdInteractiveAuthentication = false;
      X11Forwarding = false;
    };
  };

  networking.firewall.extraInputRules = ''
    ip saddr ${privateV4} tcp dport 22 accept
  '';
}
