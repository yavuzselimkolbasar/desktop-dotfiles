# System side of the developer setup. The tools and the editor are per user:
# modules/home/apps/development.nix.
{ config, lib, pkgs, ... }:

let
  features = config.dotfiles.features;
  gpu = config.dotfiles.hardware.gpu;
  user = config.dotfiles.user.name;
  home = "/home/${user}";
  owned = {
    inherit user;
    group = "users";
  };

  # Ubuntu 24.04 (glibc 2.39) with Vulkan and FUSE: what x86Sim expects.
  x86simImage = pkgs.writeTextDir "Containerfile" ''
    FROM docker.io/library/ubuntu:24.04
    RUN apt-get update \
     && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
          ca-certificates curl libvulkan1 mesa-vulkan-drivers fuse-overlayfs \
          libfuse2t64 xz-utils zstd unzip file procps \
     && rm -rf /var/lib/apt/lists/*
  '';

  # dots x86sim: Apple's iOS Simulator in its own container (x86sim.sh).
  x86sim = pkgs.writeShellApplication {
    name = "dots-x86sim";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      jq
      gnugrep
      findutils
      xdg-utils
    ]; # podman comes from the system, with its rootless helpers
    runtimeEnv = {
      GPU = gpu;
      IMAGE_CONTEXT = x86simImage;
      IMAGE_TAG = builtins.substring 0 12 (baseNameOf x86simImage);
    };
    text = builtins.readFile ./x86sim.sh;
  };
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

    # No nix-ld on purpose: NixOS can't run random downloaded Linux binaries,
    # which stops a lot of malware too. Editor extensions use the nixpkgs
    # builds of their tools (modules/home/apps/development.nix); prebuilt
    # toolchains go in a Distrobox container.
  })

  # Local models served on 127.0.0.1:11434 for Alpaca, Continue and OpenCode.
  # Vulkan uses the NVIDIA or AMD GPU and comes prebuilt (CUDA would compile
  # for an hour). Models are downloaded on demand: `ollama pull qwen3-coder`.
  (lib.mkIf features.ai {
    services.ollama = {
      enable = true;
      package = if gpu == "intel" then pkgs.ollama-cpu else pkgs.ollama-vulkan;
      # Frees the GPU memory a minute after the last question (default 5),
      # so a game started next has all of it.
      environmentVariables.OLLAMA_KEEP_ALIVE = "1m";
    };
  })

  # iPhone and iPad over USB: pairing, installing apps, browsing files.
  # AppImages run with a double-click. x86Sim, Apple's iOS Simulator on Linux,
  # runs sandboxed through dots x86sim.
  (lib.mkIf (features.development && features.apple) {
    services.usbmuxd.enable = true;

    programs.appimage = {
      enable = true;
      binfmt = true;
    };

    environment.systemPackages = [ x86sim ];

    # Containers reach the NVIDIA GPU (podman --device nvidia.com/gpu=all).
    hardware.nvidia-container-toolkit.enable = gpu == "nvidia";

    # Own btrfs subvolumes: snapshots and the offline backup skip them, so
    # 45 GB of iOS and container images never fill them.
    systemd.tmpfiles.settings.x86sim = {
      "${home}/.local".d = owned;
      "${home}/.local/share".d = owned;
      "${home}/.local/share/x86sim-sandbox".v = owned // { mode = "0700"; };
      "${home}/.local/share/containers".v = owned // { mode = "0700"; };
      "${home}/Developer".d = owned;
      "${home}/Developer/x86sim".d = owned;
    };
  })
]