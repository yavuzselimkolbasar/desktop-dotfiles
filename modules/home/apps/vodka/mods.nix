# VODKA mods (reviewed, pinned)
{ lib, pkgs }:

let
  gh =
    repo: tag: name: sha256:
    pkgs.fetchurl {
      url = "https://github.com/${repo}/releases/download/${tag}/${name}";
      inherit sha256;
    };

  vise =
    gh "letilav0/VISE" "v0.8.0" "VISE-Runner-Bundle-0.8.0-windows-x64.zip"
      "307b6ffc63b6cdb5e80cef568051075104ba65164b2d52c5b6fd64345b084982";
  nativeFirstPerson =
    gh "0xAuro/NativeFirstPerson" "v0.2.1" "NativeFirstPerson-v0.2.1.zip"
      "9f6dcafe94cf1ac9be486160e928e8b159e857da9c90214f7089a44a97d12a06";
  openAllInteriors =
    gh "AvixWinner/open-all-interiors" "v1" "open-all-interiors-v1.zip"
      "bf6f4ebe4f73bd7a102a0ad9119f931e6eea29174aee8e2a65a65690a1293f0e";
  leonidaExchange =
    gh "Geovannisz/leonida-exchange" "v1.2.2" "Leonida-Exchange-1.2.2-win64.zip"
      "0ee84ef3eaa56f0ca7ccef45e37b8b20670ad331c12e38f8eb38027770e39ec4";
  richPresence =
    gh "michaelpopi1/GTA-VI-Rich-Presence" "v1.1.0" "gta6-discord-rpc-linux.tar.gz"
      "590e1866ee26d0fcdab436a4ac68012ae4619a0a50f0d747785798aea67102af";
  viceLiving =
    gh "pictoe/vice-living" "v1.11.4" "ViceLiving.zip"
      "0c0d6ccac453ae126064b87fb9417fc49d8fc651de0c64845c8b4bee02d130f5";
  characterCreator =
    gh "pictoe/vice-living" "v1.11.4" "CharacterCreator.zip"
      "18ea52392e5009ebb03fd8f1c0f3f6e42918763588483abeece88521a2ed0df0";
  x3gps =
    gh "Alexr03/x3GPS" "v0.2.0" "x3GPS-v0.2.0.zip"
      "1834e9fb1d71f5a5bc9c174db24402a30cc508ad559cd2c42bfe00b556cc756a";
  vicePatch =
    gh "HexAbyss/vice-patch" "v0.2.0" "VicePatch.zip"
      "377b6bfdc0bd2ad06c8b87ef993c6e41defb82590108a12ae404f0021acc525d";
  turkish =
    gh "vicdum/gta-6-turkce-yama" "v1.0.7" "GTA6-Turkce-Yama.zip"
      "28d2ea11bd7ff489729f1b3c3665c93d13853f18091327736e8208249d5f4796";
  menyoo =
    gh "joeplenty/menyoo-dx12" "v4.3.1" "Menyoo-DX12-v4.3.1-Windows-x64.zip"
      "b10c54a61245d25622aab6ddca90e62f3e88004e08f414527b92a77dfb0a797e";
  leonidaPatrol = pkgs.fetchFromGitHub {
    owner = "Zockernext";
    repo = "leonida-patrol";
    rev = "e3c8599cf67b2e2494ec3b8081b20791d79b5e1e";
    hash = "sha256-sPTOJpqfamhexzl3YvtycqH4k/JYBeDnTtFNvXcThOc=";
  };

  viseIni = pkgs.writeText "vise.ini" ''
    [vise]
    tick_hz = 60
    game_tick = frame
    poll_interval_ms = 25
    log_level = info
    enable_luau_watch = true
    enable_plugin_watch = false
    enable_overlay = true
    profiles_dir = profiles
    plugins_dir = plugins
    scripts_dir = scripts

    [luau]
    max_scripts = 32
  '';

  # Rich Presence helper (runs on the host)
  rpc = pkgs.runCommand "gta6-discord-rpc-1.1.0" { } ''
    mkdir -p $out
    tar -xzf ${richPresence} -C $out
  '';

  runner = pkgs.runCommand "vodka-mods" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    set -eu
    put() {
      if [ -e "$out/$2" ]; then echo "conflict: $2" >&2; exit 1; fi
      install -D -m 444 "$1" "$out/$2"
    }
    tree() {
      (cd "$1" && find . -type f) | while read -r f; do put "$1/$f" "$2/''${f#./}"; done
    }
    seed() { install -D -m 444 "$1" "$out/.seed/$2"; }
    x() { mkdir -p "$2"; unzip -q "$1" -d "$2"; }

    # VISE
    x ${vise} vise; v=vise/VISE-Runner-Bundle-0.8.0-windows-x64
    for f in xinput1_4.dll vise_core.dll ViceHook.dll; do put $v/$f $f; done
    tree $v/profiles profiles
    for f in vise-luau vise-menu vise-mnk vise-vfs; do put $v/plugins/$f.asi plugins/$f.asi; done
    tree $v/plugins/locales plugins/locales
    tree $v/scripts/lib scripts/lib
    tree $v/licenses licenses/vise
    seed ${viseIni} vise.ini
    printf '[keys]\r\nreload_key=145\r\n' > vh.ini; seed vh.ini ViceHook.ini

    # VISE plugins
    x ${nativeFirstPerson} nfp
    put nfp/NativeFirstPerson.asi plugins/NativeFirstPerson.asi
    sed 's/^check_updates = true/check_updates = false/' nfp/NativeFirstPerson.ini > nfp.ini
    seed nfp.ini plugins/NativeFirstPerson.ini
    x ${viceLiving} vl
    put vl/mods/ViceLiving.asi plugins/ViceLiving.asi
    tree vl/mods/ViceLiving plugins/ViceLiving
    x ${characterCreator} cc
    put cc/mods/CharacterCreator.asi plugins/CharacterCreator.asi
    tree cc/mods/CharacterCreator plugins/CharacterCreator

    # VISE scripts
    x ${openAllInteriors} oai
    tree oai/open-all-interiors-v1/scripts scripts
    tree ${leonidaPatrol}/scripts scripts
    put ${leonidaPatrol}/plugins/leonida_native.asi plugins/leonida_native.asi
    x ${leonidaExchange} lx; l=lx/Leonida-Exchange
    put $l/runtime/plugins/LeonidaExchange.asi plugins/LeonidaExchange.asi
    put $l/scripts/leonida_exchange.luau LeonidaExchange/leonida_exchange.luau
    tree $l/scripts/lib LeonidaExchange/lib
    tree $l/scripts/leonida_exchange scripts/leonida_exchange
    put ${rpc}/scripts/discord_rpc.luau scripts/discord_rpc.luau

    # Native mods
    x ${x3gps} gps; put gps/x3GPS.dll mods/x3GPS.dll
    x ${vicePatch} vp; put vp/VicePatch.dll mods/VicePatch.dll
    : > off; put off mods/hexabyss-update.off
    x ${turkish} tr; put tr/gta6_tr.dll mods/gta6_tr.dll

    # Menyoo (trainer build, no network code)
    x ${menyoo} my; m=my/Menyoo-DX12-v4.3.1-Windows-x64
    put $m/bins/trainer/dxgi.dll mods/MenyooDX12.dll
    tree $m/menyooStuff menyooStuff
    put $m/addons/menyoo_chaos_pack.dll menyooStuff/plugins/menyoo_chaos_pack.dll
  '';
in
{
  inherit runner rpc;
}
