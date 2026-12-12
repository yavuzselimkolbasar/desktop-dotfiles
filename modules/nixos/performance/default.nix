# Performance without giving up security or comfort. What's deliberately NOT
# here: `mitigations=off` and turning off the memory hardening in
# security/hardening.nix, which buy a few percent at a real security cost.
{ pkgs, ... }:

{
  # sched_ext scheduler: scx_lavd, switched automatically with the power
  # profile. It knows P-cores from E-cores on hybrid Intel CPUs (12th gen+).
  # Change it at runtime with `scxctl`.
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_lavd";
      default_mode = "Auto";
    };
  };

  # Esync and large games open many files.
  systemd.settings.Manager.DefaultLimitNOFILE = "1048576";

  # ntsync: Windows sync primitives in the kernel. Wine/Proton use it when
  # present, which cuts CPU overhead in many games. Loaded best-effort (`-`),
  # so a kernel without it doesn't fail the boot; `uaccess` gives the
  # logged-in user access to the device.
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

  # Rebuilds and the weekly update yield to everything else, so they don't
  # stutter games or the desktop.
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";

  # Faster boot: nothing here needs the network to be fully up first.
  systemd.services.NetworkManager-wait-online.enable = false;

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

    # Split-lock detection deliberately slows a program that does split
    # locks; some games (often under Proton) do, and lose a lot of FPS. The
    # kernel still logs them.
    "kernel.split_lock_mitigate" = 0;
  };
}
