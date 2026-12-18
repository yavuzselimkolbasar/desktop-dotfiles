# Security: hardening
{ config, lib, ... }:

let
  bothInterfaces =
    family: settings:
    lib.concatMapAttrs (key: value: {
      "net.${family}.conf.all.${key}" = value;
      "net.${family}.conf.default.${key}" = value;
    }) settings;
in
lib.mkIf config.dotfiles.features.hardening {
  boot.kernelParams = [
    "slab_nomerge"
    "init_on_alloc=1"
    "page_alloc.shuffle=1"
    "randomize_kstack_offset=on"
  ];

  boot.blacklistedKernelModules = [
    "dccp"
    "sctp"
    "rds"
    "tipc"
    "n-hdlc"
    "ax25"
    "netrom"
    "x25"
    "rose"
    "decnet"
    "econet"
    "af_802154"
    "ipx"
    "appletalk"
    "psnap"
    "p8022"
    "p8023"
    "can"
    "atm"
    "cramfs"
    "freevxfs"
    "jffs2"
    "hfs"
  ];

  systemd.coredump.settings.Coredump.Storage = "none";

  boot.kernel.sysctl = {
    "kernel.dmesg_restrict" = 1;
    "kernel.kptr_restrict" = 2;
    "kernel.perf_event_paranoid" = 2;
    "kernel.unprivileged_bpf_disabled" = 1;
    "net.core.bpf_jit_harden" = 2;
    "kernel.sysrq" = 0;
    "kernel.yama.ptrace_scope" = 1;
    "dev.tty.ldisc_autoload" = 0;

    # Filesystem
    "fs.suid_dumpable" = 0;
    "fs.protected_hardlinks" = 1;
    "fs.protected_symlinks" = 1;
    "fs.protected_fifos" = 2;
    "fs.protected_regular" = 2;

    # Network
    "net.ipv4.conf.all.log_martians" = 1;
    "net.ipv4.tcp_rfc1337" = 1;
    "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
  }
  // bothInterfaces "ipv4" {
    accept_redirects = 0;
    secure_redirects = 0;
    send_redirects = 0;
    accept_source_route = 0;
    rp_filter = 1;
  }
  // bothInterfaces "ipv6" {
    accept_redirects = 0;
    accept_source_route = 0;
  };
}
