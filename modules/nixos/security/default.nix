# Security
{
  imports = [
    ./privileges.nix
    ./hardening.nix
    ./apparmor.nix
    ./alerts.nix
    ./antivirus.nix
    ./app-firewall.nix
    ./intrusion-detection.nix
    ./ransomware-traps.nix
    ./honeypots.nix
  ];
}
