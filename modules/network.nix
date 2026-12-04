{ lib, hostConfig, ... }:

let
  profile = hostConfig.nextdnsProfile;

  # DNS-over-TLS servers ("IP#TLS-name" is the systemd-resolved syntax).
  servers =
    if profile != null then
      [
        "45.90.28.0#${profile}.dns.nextdns.io"
        "2a07:a8c0::#${profile}.dns.nextdns.io"
        "45.90.30.0#${profile}.dns.nextdns.io"
        "2a07:a8c1::#${profile}.dns.nextdns.io"
      ]
    else
      [
        "9.9.9.9#dns.quad9.net"
        "2620:fe::fe#dns.quad9.net"
        "149.112.112.112#dns.quad9.net"
        "2620:fe::9#dns.quad9.net"
      ];
in
{
  networking = {
    hostName = hostConfig.hostname;
    networkmanager = {
      enable = true;
      # Don't hand DHCP-provided DNS servers to resolved: all lookups go
      # through the encrypted servers below.
      dns = lib.mkForce "none";
      wifi.macAddress = "stable"; # per-network random MAC
    };

    firewall = {
      enable = true;
      # GSConnect / KDE Connect
      allowedTCPPortRanges = [
        {
          from = 1714;
          to = 1764;
        }
      ];
      allowedUDPPortRanges = [
        {
          from = 1714;
          to = 1764;
        }
      ];
    };
  };

  # Encrypted DNS, replaces the NextDNS CLI daemon and its resolv.conf hack.
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNS = servers;
      FallbackDNS = servers;
      DNSOverTLS = true;
      Domains = [ "~." ];
      LLMNR = false;
      MulticastDNS = false;
    };
  };
}
