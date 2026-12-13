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
in
{
  networking.networkmanager = {
    enable = true;
    # DHCP-provided DNS servers are ignored: every lookup is encrypted.
    dns = lib.mkForce "none";
    wifi.macAddress = "stable"; # a different random MAC per network
    # Ethernet keeps the real MAC: virtual switches (Hyper-V) and routers with
    # DHCP reservations drop or ignore an unknown one, and a wired desktop is
    # not tracked across networks anyway.
    # IPv6: temporary addresses for outgoing connections, so sites can't
    # track the device by its address.
    settings.connection."ipv6.ip6-privacy" = 2;
  };

  # Tailscale: your devices on one private network, from anywhere. The
  # coordination server only sees which devices exist; traffic is end-to-end
  # encrypted (WireGuard). Encrypted DNS stays in charge: log in with
  # `sudo tailscale up --accept-dns=false` and use devices' 100.x addresses.
  services.tailscale = lib.mkIf config.dotfiles.network.tailscale {
    enable = true;
    openFirewall = true; # UDP 41641: direct connections instead of relays
    extraDaemonFlags = [ "--no-logs-no-support" ];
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

  # Inbound firewall (nftables). Everything unsolicited is dropped silently;
  # outbound connections are checked per program by OpenSnitch
  # (security/app-firewall.nix). Replies to your own connections, loopback and
  # the ICMP that IPv6 needs to work are allowed by the NixOS defaults.
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    rejectPackets = false; # drop: scanners get no answer
    allowPing = true;
    pingLimit = "2/second burst 5 packets";
    logRefusedConnections = true; # journalctl -k | grep refused
    logReversePathDrops = true;

    # GSConnect / KDE Connect, only from local networks, never the internet.
    extraInputRules = ''
      ip saddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } meta l4proto { tcp, udp } th dport 1714-1764 accept
      ip6 saddr { fe80::/10, fc00::/7 } meta l4proto { tcp, udp } th dport 1714-1764 accept
    '';
  };
}
