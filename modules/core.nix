{ lib, hostConfig, ... }:

{
  assertions = [
    {
      assertion = lib.elem hostConfig.cpu [ "intel" "amd" ];
      message = "hostConfig.cpu must be \"intel\" or \"amd\".";
    }
    {
      assertion = lib.elem hostConfig.gpu [ "intel" "amd" "nvidia" ];
      message = "hostConfig.gpu must be \"intel\", \"amd\" or \"nvidia\".";
    }
    {
      assertion = hostConfig.useDisko -> hostConfig.disk != null;
      message = "hostConfig.disk must be set when useDisko = true.";
    }
  ];

  # ==================================================
  # TIME, LOCALE, KEYBOARD
  # ==================================================
  time.timeZone = hostConfig.timezone;

  i18n = {
    defaultLocale = hostConfig.locale;
    extraLocaleSettings = {
      LC_MEASUREMENT = "en_GB.UTF-8";
      LC_TIME = "en_GB.UTF-8";
    };
  };

  services.xserver.xkb = {
    layout = hostConfig.keyboard;
    variant = hostConfig.keyboardVariant;
  };
  console.useXkbConfig = true;

  # ==================================================
  # USERS
  # ==================================================
  users.users.${hostConfig.username} = {
    isNormalUser = true;
    description = hostConfig.fullName;
    extraGroups = [
      "wheel"
      "networkmanager"
      "gamemode"
    ];
  };

  # No root password: use sudo from the admin account.
  users.users.root.hashedPassword = "!";

  # ==================================================
  # NIX
  # ==================================================
  nixpkgs.config.allowUnfree = true;

  nix = {
    channel.enable = false; # flakes only
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      allowed-users = [ "@wheel" ];
      trusted-users = [ "root" ];
    };
    optimise.automatic = true;
  };

  # nh: nicer rebuilds (`nh os switch`) and automatic garbage collection.
  programs.nh = {
    enable = true;
    flake = "/etc/nixos";
    clean = {
      enable = true;
      extraArgs = "--keep-since 7d --keep 5";
    };
  };

  system.stateVersion = hostConfig.stateVersion;
}
