# System side of the developer setup. The tools and the editor are per user:
# modules/home/apps/development.nix.
{ config, lib, pkgs, ... }:

let
  features = config.dotfiles.features;
  gpu = config.dotfiles.hardware.gpu;
in
lib.mkMerge [
  (lib.mkIf features.development {
    # Containers without a root daemon. Distrobox runs any distro's toolchain
    # (Ubuntu, Arch, ...) as if it were installed, for things Nix doesn't have.
    virtualisation.podman = {
      enable = true;
      dockerCompat = true; # `docker` commands work
      defaultNetwork.settings.dns_enabled = true;
    };

    # Prebuilt Linux programs (editor extensions, npm and pip binaries, SDKs)
    # expect a normal /lib loader; nix-ld provides one.
    programs.nix-ld.enable = true;
  })

  # Local models served on 127.0.0.1:11434 for Alpaca, Continue and OpenCode.
  # Vulkan uses the NVIDIA or AMD GPU and comes prebuilt (CUDA would compile
  # for an hour). Models are downloaded on demand: `ollama pull qwen3-coder`.
  (lib.mkIf features.ai {
    services.ollama = {
      enable = true;
      package = if gpu == "intel" then pkgs.ollama-cpu else pkgs.ollama-vulkan;
    };
  })

  # iPhone and iPad over USB: pairing, installing apps, browsing files.
  (lib.mkIf (features.development && features.apple) {
    services.usbmuxd.enable = true;
  })
]