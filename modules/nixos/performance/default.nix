{ ... }:

{
  # sched_ext scheduler: scx_lavd, switched automatically with the power
  # profile. Change it at runtime with `scxctl`.
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_lavd";
      default_mode = "Auto";
    };
  };

  # Esync and large games open many files.
  systemd.settings.Manager.DefaultLimitNOFILE = "1048576";

  boot.kernel.sysctl = {
    # Network throughput and latency
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.tcp_fastopen" = 3;
    "net.core.rmem_max" = 16777216;
    "net.core.wmem_max" = 16777216;

    # Memory, tuned for zram: swapping to compressed RAM is cheap.
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.vfs_cache_pressure" = 50;

    "fs.pipe-max-size" = 8388608;
    "kernel.nmi_watchdog" = 0;
  };
}
