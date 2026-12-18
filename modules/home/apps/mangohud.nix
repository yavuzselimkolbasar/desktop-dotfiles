# MangoHud
{ lib, osConfig, ... }:

lib.mkIf osConfig.dotfiles.features.gaming {
  programs.mangohud = {
    enable = true;
    enableSessionWide = false;
    settings = {
      fps = true;
      frame_timing = true;
      cpu_stats = true;
      cpu_temp = true;
      gpu_stats = true;
      gpu_temp = true;
      ram = true;
      vram = true;
      font_size = 24;
      background_alpha = 0.4;
      position = "top-left";
      toggle_hud = "F12";
    };
  };
}
