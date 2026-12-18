# Locale
{ config, ... }:

let
  cfg = config.dotfiles.locale;
in
{
  time.timeZone = cfg.timezone;

  i18n = {
    defaultLocale = cfg.language;
    extraLocaleSettings = {
      LC_MEASUREMENT = "en_GB.UTF-8";
      LC_TIME = "en_GB.UTF-8";
    };
  };

  services.xserver.xkb = {
    inherit (cfg.keyboard) layout variant;
  };
  console.useXkbConfig = true;
}
