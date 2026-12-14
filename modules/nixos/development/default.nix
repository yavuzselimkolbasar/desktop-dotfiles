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

  # Ubuntu 24.04 (glibc 2.39) with Vulkan and FUSE: what x86Sim expects;
  # socat passes the published hub port on to it (x86sim.sh). The second
  # group is what `x86sim dev` (building iOS apps with Swift) asks for; the
  # container can't install packages itself (no root inside).
  # libpython3.12t64 and libsqlite3-0: libraries the Swift toolchain's lldb
  # needs that the python3 package doesn't bring. liblzma-dev and zlib1g-dev:
  # headers xtool's build (its unxip dependency) compiles against. llvm:
  # llvm-lipo, which the Metal toolchain step needs.
  #
  # xtool needs libimobiledevice 1.4.0; Ubuntu 24.04 has 1.3.0 (so its
  # libimobiledevice-dev is left out). It and the libraries it needs are built
  # into /usr/local from their official releases, in dependency order, each
  # checked against the SHA-256 sum recorded here. libtatsu isn't in x86Sim's
  # docs but libimobiledevice 1.4.0 requires it.
  x86simImage = pkgs.writeTextDir "Containerfile" ''
    FROM docker.io/library/ubuntu:24.04
    RUN apt-get update \
     && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
          ca-certificates curl libvulkan1 mesa-vulkan-drivers fuse-overlayfs \
          libfuse2t64 xz-utils zstd unzip file procps socat \
          build-essential git zip bzip2 pkg-config libssl-dev \
          libcurl4-openssl-dev libxml2-dev libncurses6 python3 python3-venv \
          libpython3.12t64 libsqlite3-0 poppler-utils libheif-examples \
          ninja-build rsync liblzma-dev zlib1g-dev llvm \
     && rm -rf /var/lib/apt/lists/*
    # The image's own "ubuntu" user has uid 1000 (yours) and home /home/ubuntu;
    # without it podman adds you with your name and home (x86sim.sh). llvm-lipo
    # is only installed under its versioned path.
    RUN userdel --remove ubuntu \
     && ln -s /usr/lib/llvm-*/bin/llvm-lipo /usr/local/bin/llvm-lipo
    RUN set -eu; mkdir /tmp/src; cd /tmp/src; \
     printf '%s\n' \
      "67be9ee3169366589c92dc7c22809b90f51911dd9de22520c39c9a64fb047c9c  libplist-2.6.0.tar.bz2" \
      "96ec4eb2b1e217392149eafb2b5c3cd3e7110200f0e2bb5003c37d3ead7244ef  libimobiledevice-glue-1.3.0.tar.bz2" \
      "c35bf68f8e248434957bd5b234c389b02206a06ecd9303a7fb931ed7a5636b16  libusbmuxd-2.1.0.tar.bz2" \
      "536fa228b14f156258e801a7f4d25a3a9dd91bb936bf6344e23171403c57e440  libtatsu-1.0.5.tar.bz2" \
      "23cc0077e221c7d991bd0eb02150a0d49199bcca1ddf059edccee9ffd914939d  libimobiledevice-1.4.0.tar.bz2" \
      > SHA256SUMS; \
     for nv in "libplist 2.6.0" "libimobiledevice-glue 1.3.0" "libusbmuxd 2.1.0" "libtatsu 1.0.5" "libimobiledevice 1.4.0"; do \
       set -- $nv; \
       curl -fsSLO "https://github.com/libimobiledevice/$1/releases/download/$2/$1-$2.tar.bz2"; \
     done; \
     sha256sum -c SHA256SUMS; \
     for nv in "libplist 2.6.0" "libimobiledevice-glue 1.3.0" "libusbmuxd 2.1.0" "libtatsu 1.0.5" "libimobiledevice 1.4.0"; do \
       set -- $nv; \
       tar -xjf "$1-$2.tar.bz2"; \
       (cd "$1-$2" && ./configure --prefix=/usr/local --disable-static --without-cython >/dev/null \
         && make -j"$(nproc)" >/dev/null && make install >/dev/null); \
       ldconfig; \
     done; \
     cd /; rm -rf /tmp/src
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
  # AppImages run with `appimage-run file.AppImage`. x86Sim, Apple's iOS
  # Simulator on Linux, runs sandboxed through dots x86sim.
  (lib.mkIf (features.development && features.apple) {
    services.usbmuxd.enable = true;

    # No binfmt (AppImages starting by themselves when executed): the kernel
    # rule applies inside containers too, where its interpreter
    # (/run/binfmt/appimage_type_2) doesn't exist, so x86Sim's AppImage failed
    # with "required file not found" in its container. Without it, a downloaded
    # AppImage also no longer runs just by being executed.
    programs.appimage = {
      enable = true;
      binfmt = false;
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