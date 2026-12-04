{ lib, pkgs, hostConfig, ... }:

{
  # ==================================================
  # GNOME + GDM (Wayland)
  # ==================================================
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.gnome.core-apps.enable = false; # apps are picked in home/packages.nix
  services.gnome.gnome-remote-desktop.enable = false; # not needed, one less listening service

  environment.gnome.excludePackages = with pkgs; [
    gnome-tour
    gnome-user-docs
    yelp
  ];

  services.flatpak.enable = true;

  environment.sessionVariables.NIXOS_OZONE_WL = "1"; # Electron/Chromium apps on Wayland

  fonts.packages = with pkgs; [
    inter
    noto-fonts
    noto-fonts-color-emoji
  ];

  # ==================================================
  # DUAL BOOT: `winboot` reboots straight into Windows once
  # ==================================================
  environment.systemPackages = lib.optionals hostConfig.dualBoot [
    pkgs.efibootmgr
    (pkgs.writeShellApplication {
      name = "winboot";
      runtimeInputs = with pkgs; [
        efibootmgr
        gnugrep
      ];
      text = ''
        bootnum=$(efibootmgr | grep -i "Windows Boot Manager" | grep -oP '^Boot\K[0-9A-Fa-f]{4}' | head -n1 || true)
        if [ -z "$bootnum" ]; then
          echo "Error: Windows Boot Manager not found" >&2
          exit 1
        fi
        /run/wrappers/bin/pkexec efibootmgr --bootnext "$bootnum" >/dev/null
        systemctl reboot
      '';
    })
  ];
}
