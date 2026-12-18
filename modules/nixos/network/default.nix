# Network
{ config, lib, ... }:

let
  profile = config.dotfiles.network.nextdnsProfile;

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
in
{
  networking.networkmanager = {
    enable = true;
    dns = lib.mkForce "none";
    wifi.macAddress = "stable";
    settings.connection."ipv6.ip6-privacy" = 2;
  };

  services.tailscale = lib.mkIf config.dotfiles.network.tailscale {
    enable = true;
    openFirewall = true;
    extraDaemonFlags = [ "--no-logs-no-support" ];
  };

  assertions = [
    {
      assertion =
        config.dotfiles.vodka.network != "mullvad"
        || (config.dotfiles.network.mullvad && config.dotfiles.security.appFirewall);
      message = "dotfiles.vodka.network = \"mullvad\" needs dotfiles.network.mullvad and dotfiles.security.appFirewall.";
    }
  ];

  services.mullvad-vpn = lib.mkIf config.dotfiles.network.mullvad {
    enable = true;
    gui.enable = true;
    enableExcludeWrapper = false;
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

  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    rejectPackets = false;
    allowPing = true;
    pingLimit = "2/second burst 5 packets";
    logRefusedConnections = true;
    logReversePathDrops = true;

    extraInputRules = ''
      ip saddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } meta l4proto { tcp, udp } th dport 1714-1764 accept
      ip6 saddr { fe80::/10, fc00::/7 } meta l4proto { tcp, udp } th dport 1714-1764 accept
    '';
  };
}
