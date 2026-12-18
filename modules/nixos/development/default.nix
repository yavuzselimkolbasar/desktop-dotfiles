# Development (system)
{
  config,
  lib,
  pkgs,
  ...
}:

let
  features = config.dotfiles.features;
  gpu = config.dotfiles.hardware.gpu;
  user = config.dotfiles.user.name;
  home = "/home/${user}";
  owned = {
    inherit user;
    group = "users";
  };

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

  x86sim = pkgs.writeShellApplication {
    name = "dots-x86sim";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      jq
      gnugrep
      findutils
      xdg-utils
    ];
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
    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
    };

  })

  (lib.mkIf features.ai {
    services.ollama = {
      enable = true;
      package = if gpu == "intel" then pkgs.ollama-cpu else pkgs.ollama-vulkan;
      environmentVariables.OLLAMA_KEEP_ALIVE = "1m";
    };
  })

  (lib.mkIf (features.development && features.apple) {
    services.usbmuxd.enable = true;

    programs.appimage = {
      enable = true;
      binfmt = false;
    };

    environment.systemPackages = [ x86sim ];

    hardware.nvidia-container-toolkit.enable = gpu == "nvidia";

    systemd.tmpfiles.settings.x86sim = {
      "${home}/.local".d = owned;
      "${home}/.local/share".d = owned;
      "${home}/.local/share/x86sim-sandbox".v = owned // {
        mode = "0700";
      };
      "${home}/.local/share/containers".v = owned // {
        mode = "0700";
      };
      "${home}/Developer".d = owned;
      "${home}/Developer/x86sim".d = owned;
    };
  })
]
