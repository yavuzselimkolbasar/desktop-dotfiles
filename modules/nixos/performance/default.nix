# Performance
{ pkgs, ... }:

{
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_lavd";
      default_mode = "Auto";
    };
  };

  systemd.settings.Manager.DefaultLimitNOFILE = "1048576";

  systemd.services.ntsync = {
    description = "Load the ntsync module for Wine/Proton";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "-${pkgs.kmod}/bin/modprobe ntsync";
      RemainAfterExit = true;
    };
  };
  services.udev.extraRules = ''
    KERNEL=="ntsync", TAG+="uaccess"
  '';

  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";

  systemd.services.NetworkManager-wait-online.enable = false;

  boot.kernel.sysctl = {
    # Network throughput and latency
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.tcp_fastopen" = 3;
    "net.core.rmem_max" = 16777216;
    "net.core.wmem_max" = 16777216;

    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.vfs_cache_pressure" = 50;

    "fs.pipe-max-size" = 8388608;
    "kernel.nmi_watchdog" = 0;

    "kernel.split_lock_mitigate" = 0;
  };
}
