{ config, lib, ... }:

let
  profile = config.dotfiles.network.nextdnsProfile;

  # DNS-over-TLS servers, in systemd-resolved's "IP#TLS-name" syntax.
  dnsServers =
    if profile != null then
      map (ip: "${ip}#${profile}.dns.nextdns.io") [
        "45.90.28.0"
        "2a07:a8c0::"
        "45.90.30.0"
        "2a07:a8c1::"
      ]
    else
      map (ip: "${ip}#dns.quad9.net") [
        "9.9.9.9"
        "2620:fe::fe"
        "149.112.112.112"
        "2620:fe::9"
      ];

  portRange = from: to: [ { inherit from to; } ];
in
{
  networking.networkmanager = {
    enable = true;
    # DHCP-provided DNS servers are ignored: every lookup is encrypted.
    dns = lib.mkForce "none";
    wifi.macAddress = "stable"; # a different random MAC per network
  };

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNS = dnsServers;
      FallbackDNS = dnsServers;
      DNSOverTLS = true;
      Domains = [ "~." ];
      LLMNR = false;
      MulticastDNS = false;
    };
  };

  networking.firewall = {
    enable = true;
    # GSConnect / KDE Connect
    allowedTCPPortRanges = portRange 1714 1764;
    allowedUDPPortRanges = portRange 1714 1764;
  };
}
