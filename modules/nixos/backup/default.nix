{
  imports = [
    ./snapshots.nix # snapper: hourly /home, daily /
    ./offline.nix # restic to a USB drive, started by plugging it in
  ];
}
