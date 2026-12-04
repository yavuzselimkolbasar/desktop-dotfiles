# Template host. The installer creates hosts/<your-hostname>/ with the same
# layout; this one exists so CI can check that the configuration evaluates.
{
  username = "user";
  fullName = "Example User";

  timezone = "Europe/Istanbul";
  keyboard = "us";

  cpu = "intel";
  gpu = "nvidia";
  nvidiaOpen = true;

  kernel = "cachyos-latest";

  disk = "/dev/disk/by-id/nvme-EXAMPLE_DISK";
  encrypt = true;
  secureBoot = true;
  dualBoot = true;

  stateVersion = "26.05";
}
