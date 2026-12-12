{
  imports = [
    ./privileges.nix # sudo-rs, dbus-broker, kernel image protection
    ./hardening.nix # kernel parameters, sysctls, unused kernel modules
    ./apparmor.nix
    ./alerts.nix # one notification path for every layer below
    ./antivirus.nix # ClamAV, real-time + weekly scan
    ./app-firewall.nix # OpenSnitch
    ./intrusion-detection.nix # Falco
    ./ransomware-traps.nix # decoy files watched by Falco
    ./honeypots.nix # fake credentials watched by Falco
  ];
}
