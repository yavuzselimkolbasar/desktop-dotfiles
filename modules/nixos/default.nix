# Entry point for every machine. Each area lives in its own folder; nothing
# here is machine-specific — machines only set `dotfiles.*` options.
{ inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.lanzaboote.nixosModules.lanzaboote
    inputs.disko.nixosModules.disko

    ./options.nix

    ./system # boot, kernel, disk layout, nix, users, locale
    ./hardware # cpu, graphics, audio, storage, peripherals
    ./desktop # gnome, fonts, flatpak
    ./network # networkmanager, encrypted dns, inbound firewall
    ./security # hardening, antivirus, app firewall, intrusion detection, traps
    ./backup # btrfs snapshots, offline restic backups
    ./performance # scheduler, sysctl tuning
    ./gaming
    ./development # containers, local AI, iPhone access
    ./maintenance # automatic upgrades
    ./tools # the `dots` command
    ./home-manager.nix
  ];
}
