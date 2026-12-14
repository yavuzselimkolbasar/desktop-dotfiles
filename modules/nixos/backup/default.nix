{
  imports = [
    ./snapshots.nix # snapper: hourly /home, daily /
    ./offline.nix # restic to a USB drive, started by plugging it in
    ./drive.nix # restic to a folder on a second internal drive, daily
  ];
}
