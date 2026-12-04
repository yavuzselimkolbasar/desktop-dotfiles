# Installer ISO. Boots to a console and starts `dotfiles-install` on tty1.
{
  lib,
  pkgs,
  modulesPath,
  inputs,
  self,
  ...
}:

let
  system = "x86_64-linux";

  # Flake inputs plus their own inputs (e.g. the CachyOS overlay's pinned nixpkgs).
  inputSources =
    depth: set:
    lib.concatMap (
      input: [ input.outPath ] ++ lib.optionals (depth > 0) (inputSources (depth - 1) (input.inputs or { }))
    ) (lib.attrValues (removeAttrs set [ "self" ]));

  installer = pkgs.writeShellApplication {
    name = "dotfiles-install";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      gnugrep
      gnused
      gawk
      findutils
      pciutils
      efibootmgr
      curl
      git
      networkmanager
      cryptsetup
      inputs.disko.packages.${system}.disko
    ];
    text = builtins.readFile ./install.sh;
  };
in
{
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix" ];

  nixpkgs.hostPlatform = system;

  # Newest kernel for the best hardware support (Wi-Fi, new GPUs/CPUs).
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.supportedFilesystems.zfs = lib.mkForce false;

  networking.wireless.enable = lib.mkForce false; # NetworkManager (nmtui) instead
  networking.networkmanager.enable = true;

  isoImage.squashfsCompression = "zstd -Xcompression-level 15";
  isoImage.volumeID = "NIXOS_DOTFILES";

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Same caches the installed system uses, so the CachyOS kernel is downloaded.
    substituters = [
      "https://cache.nixos.org"
      "https://cache.lantian.pub/lantian"
    ];
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
    ];
  };

  # The configuration that gets installed. Flake inputs are preloaded into the
  # ISO's store so the installer doesn't need to fetch them from GitHub.
  environment.etc."dotfiles".source = self;
  system.extraDependencies = lib.unique (inputSources 1 inputs);

  environment.systemPackages = [
    installer
    pkgs.git
  ];

  # Start the installer automatically on the first console.
  programs.bash.interactiveShellInit = ''
    if [ "$(tty)" = "/dev/tty1" ] && [ ! -e /tmp/.dotfiles-install-started ]; then
      touch /tmp/.dotfiles-install-started
      sudo dotfiles-install || true
      echo
      echo "Run 'sudo dotfiles-install' to start the installer again."
    fi
  '';
}
