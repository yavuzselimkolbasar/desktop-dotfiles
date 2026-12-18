# vodka-sandbox: VODKA (an Xbox Series title from your own game files, through
# Proton) inside a bubblewrap sandbox. Inside it the program sees only:
#   - the read-only system (/nix/store, /etc) and the GPU driver
#   - GPU, controller and sound devices, the display and PipeWire sockets
#   - VODKA (+ your imported runtimes) at /opt/vodka and the game at
#     /run/media/vodka-game, both read-only
#   - a private home: ~/$DATA_DIR/home (Proton prefix, saves, caches)
# No network (or only Mullvad: NET below), no D-Bus, keyring or SSH/GPG
# agents, none of your own files.
#
# Set by Nix (modules/home/apps/vodka): VODKA, LAUNCHER_RUNTIME, SETTINGS,
# SHORTCUTS, UMU, PROTON_GE, GAME_DIR, DATA_DIR, GAME_NAME, and optionally
# MODS (the reviewed mod files, mods.nix), NET ("none" or "mullvad"), PASTA,
# VPN_UP and RESOLV (net.nix, vpn-up.sh).
#
# With MODS, the program folder is VODKA + runtimes + MODS read-only, with a
# writable layer on top in ~/$DATA_DIR/runner: what VISE, Menyoo and the
# other mods write (settings, logs) lands there and survives updates.
#
# With NET=mullvad the game gets a Mullvad tunnel of its own, whether or not
# the system's Mullvad is on, and other programs are not affected. pasta (a
# copy of its own, net.nix) gives the sandbox a network, and vpn-up.sh
# brings up WireGuard in it with routes that only lead into the tunnel. The
# app firewall (security/app-firewall.nix, 012/013-vodka) lets that pasta
# send only WireGuard. Set up once with `vodka-vpn-setup`.

usage() {
  cat >&2 <<EOF
Usage:
  vodka-sandbox --play [--story]        play: your saves, or the Story saves (data-story)
  vodka-sandbox --launcher              the VODKA launcher (Game folder: /run/media/vodka-game)
  vodka-sandbox [--story] -- ARGS       VODKA's linux/run.sh with ARGS, e.g. -- --prepare full
  vodka-sandbox --setup -- --check      VODKA's linux/setup.sh
  vodka-sandbox --import-runtimes DIR   copy DLSS/FSR/XeSS/SDL3... from DIR, checksum-verified
  vodka-sandbox --shortcuts             add "$GAME_NAME" to Steam (closed) and Cartridges
  vodka-sandbox --shell                 a shell inside the sandbox, for checking
EOF
}
die() {
  echo "vodka-sandbox: $*" >&2
  # Started from Steam or Cartridges: say why, on the desktop.
  if [[ ! -t 2 ]]; then
    notify-send -a "$GAME_NAME" -i applications-games "$GAME_NAME didn't start" "$*" 2>/dev/null || true
  fi
  exit 1
}

# Steam starts shortcuts with its own PATH and its overlay preloaded; the
# sandbox starts from a clean environment anyway.
unset LD_PRELOAD
: "${USER:=$(id -un)}"
export PATH="$PATH:/run/wrappers/bin:/run/current-system/sw/bin"

# Steam runs shortcuts in a container of its own, where the Mullvad tunnel's
# user namespace can't be set up. Start again outside it, through the user's
# systemd, and wait, so Steam still sees the game running.
if [[ -e /.host-etc && -z ${VODKA_ON_HOST:-} ]]; then
  pass=(--setenv VODKA_ON_HOST=1)
  while IFS='=' read -r name _; do
    case $name in
      DISPLAY | WAYLAND_DISPLAY | XAUTHORITY | XDG_SESSION_DESKTOP | LARP_* | VODKA_* | VKD3D_* | DXVK_* | PROTON_* | GAMEID | SteamGameId | SteamAppId | SteamOverlayGameId | GAMESCOPE_WAYLAND_DISPLAY)
        pass+=(--setenv "$name=${!name}")
        ;;
    esac
  done < <(env)
  exec systemd-run --user --wait --collect --quiet "${pass[@]}" -- "$0" "$@"
fi

here="$HOME/$DATA_DIR"
sandbox_home="$here/home"
runtimes="$here/runtimes"
upper="$here/runner"
work="$here/.runner-work"
: "${MODS:=}" "${NET:=none}" "${PASTA:=}" "${RESOLV:=}"
app=/opt/vodka
game_mount=/run/media/vodka-game

mode=run script=run.sh play=0 story=0 shell=0 rw_game=0 import_from=
while (($#)); do
  case $1 in
    --play) play=1 ;;
    --story) story=1 ;;
    --rw-game) rw_game=1 ;;
    --shell) shell=1 ;;
    --setup) script=setup.sh ;;
    --launcher) mode=launcher ;;
    --shortcuts) mode=shortcuts ;;
    --import-runtimes)
      mode=import
      shift
      import_from=${1:-}
      [[ -n $import_from ]] || die "--import-runtimes needs a folder"
      ;;
    --) shift; break ;;
    -h | --help) usage; exit 0 ;;
    *) usage; die "unknown option $1 (run.sh arguments go after --)" ;;
  esac
  shift
done

mkdir -p "$sandbox_home"
chmod 700 "$here" "$sandbox_home"

# --- Helpers outside the sandbox ------------------------------------------

if [[ $mode == shortcuts ]]; then
  exec "$SHORTCUTS" "$here/vodka-sandbox" "$GAME_NAME"
fi

if [[ $mode == import ]]; then
  # Only files the VODKA launcher itself would install: their SHA-256 must be
  # one of the checksums built into the launcher. D3D12 (the Agility SDK) is
  # left out on purpose: VODKA's Linux guide says not to use it.
  import_from=$(realpath -e -- "$import_from") || die "no such folder"
  known=$(grep -aoE '[0-9A-Fa-f]{64}' "$VODKA/vodka-launcher-native" | tr 'A-F' 'a-f' | sort -u)
  copied=0 skipped=0
  while IFS= read -r -d '' file; do
    rel=${file#"$import_from"/}
    sum=$(sha256sum "$file" | cut -d' ' -f1)
    if grep -qx "$sum" <<<"$known"; then
      install -D -m 444 "$file" "$runtimes/$rel"
      copied=$((copied + 1))
    else
      echo "skipped (not a known VODKA runtime file): $rel" >&2
      skipped=$((skipped + 1))
    fi
  done < <(find "$import_from"/{SDL3.dll,sdl3-license.txt,dlss,dlss-int8,fsr,xess,streamline,mfg} \
    -type f -print0 2>/dev/null || true)
  echo "Imported $copied runtime files into $runtimes ($skipped skipped)." >&2
  exit 0
fi

# --- The sandbox -----------------------------------------------------------

# Started from Steam or Cartridges (no terminal): keep the output in launch.log.
if [[ ! -t 2 ]]; then
  exec >>"$here/launch.log" 2>&1
  printf '\n=== %s: %s %s\n' "$(date '+%F %T')" "$mode" "$*"
fi

[[ -f $GAME_DIR/game_scarlett_master.exe ]] ||
  die "game not found (is its drive mounted?): $GAME_DIR"

# Settings from dotfiles.vodka.settings, unless already set in the environment.
while IFS= read -r line; do
  [[ $line =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || continue
  [[ -n ${!BASH_REMATCH[1]+x} ]] || export "${BASH_REMATCH[1]}=${BASH_REMATCH[2]}"
done <"$SETTINGS"

# Imported runtimes, found where VODKA's launcher would install them.
set_default() { [[ -n ${!1:-} ]] || export "$1=$2"; }
[[ -d $runtimes/dlss ]] && set_default LARP_DLSS_PATH "$app/dlss"
[[ -d $runtimes/streamline ]] && set_default LARP_STREAMLINE_DIR "$app/streamline"
[[ -d $runtimes/xess ]] && set_default LARP_XESS_PATH "$app/xess"
[[ -d $runtimes/fsr ]] && set_default LARP_FSR_PATH "$app/fsr"
[[ -f $runtimes/SDL3.dll ]] && set_default LARP_SDL_PATH "$app" # DualSense/DualShock support
[[ -f $sandbox_home/.local/share/vodka/bindings.ini ]] &&
  set_default LARP_MNK_BINDINGS "$HOME/.local/share/vodka/bindings.ini"

# Steam's Game Mode (gamescope): borderless fills its output without a mode switch.
if [[ -n ${GAMESCOPE_WAYLAND_DISPLAY:-} || ${XDG_SESSION_DESKTOP:-} == gamescope ]]; then
  set_default LARP_DISPLAY_MODE borderless
fi

# The Story entry has saves of its own; the other uses VODKA's default (data).
if ((story)); then export LARP_DATA_DIR="$HOME/.local/share/vodka/data-story"; fi
if ((play)); then
  saves=${LARP_DATA_DIR:-$HOME/.local/share/vodka/data}
  saves="$sandbox_home${saves#"$HOME"}/7952987A/saves"
  [[ -d $saves && -n $(ls -A "$saves") ]] ||
    die "no saves in $saves: refusing to start on empty saves (copy them in first)"
fi

# One game, launcher or shader preparation at a time: they share one prefix.
if ((!shell)) && [[ $script != setup.sh ]]; then
  exec 9>"$here/.running.lock"
  flock -n 9 || die "VODKA is already running in the sandbox"
fi

# The newest GE-Proton installed for Steam, else the system's Proton-GE.
proton=$PROTON_GE best=-1
for dir in "$HOME"/.local/share/Steam/compatibilitytools.d/GE-Proton*; do
  [[ -x $dir/proton && ${dir##*/} =~ ^GE-Proton([0-9]+)-([0-9]+) ]] || continue
  version=$((10#${BASH_REMATCH[1]} * 1000 + 10#${BASH_REMATCH[2]}))
  if ((version > best)); then best=$version proton=$dir; fi
done

run=/run/user/$(id -u)
args=(
  --die-with-parent --new-session
  --unshare-user --unshare-pid --unshare-uts --unshare-cgroup-try
  --hostname vodka
  # read-only system
  --ro-bind /nix/store /nix/store
  --ro-bind /etc /etc
  --ro-bind-try /.host-etc /.host-etc # inside Steam's environment /etc links here
  --ro-bind-try /bin /bin
  --ro-bind-try /usr /usr
  --tmpfs /run
  --ro-bind /run/current-system /run/current-system
  --ro-bind-try /run/opengl-driver /run/opengl-driver
  --ro-bind-try /run/opengl-driver-32 /run/opengl-driver-32
  --ro-bind /sys /sys
  --proc /proc
  # devices: a fresh /dev, plus GPU and controllers
  --dev /dev
  --dev-bind-try /dev/dri /dev/dri
  --dev-bind-try /dev/input /dev/input
  --dev-bind-try /dev/uinput /dev/uinput
  --tmpfs /tmp
  --ro-bind-try /tmp/.X11-unix /tmp/.X11-unix
  # a private runtime folder with only the display and sound sockets
  --dir "$run" --chmod 700 "$run"
  # the private home, then the read-only parts
  --bind "$sandbox_home" "$HOME"
  --ro-bind "$proton" "$proton"
  --clearenv
  --setenv HOME "$HOME"
  --setenv USER "$USER"
  --setenv LOGNAME "$USER"
  --setenv PATH "$UMU/bin:/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin"
  --setenv LANG "${LANG:-C.UTF-8}"
  --setenv TERM "${TERM:-xterm-256color}"
  --setenv XDG_RUNTIME_DIR "$run"
  --setenv PROTONPATH "$proton"
  --setenv LARP_GAME_EXE "$game_mount/game_scarlett_master.exe"
)
# VODKA plus the imported runtimes as one read-only folder (runtimes on top).
layers=(--overlay-src "$VODKA")
if [[ -d $runtimes ]] && [[ -n $(ls -A "$runtimes") ]]; then
  layers+=(--overlay-src "$runtimes")
fi
if [[ -n $MODS ]]; then
  # The writable layer needs every folder of the layers below as a writable
  # folder of its own (store folders are read-only, and overlayfs would copy
  # that up), and a writable copy of each settings file the mods change.
  mkdir -p "$upper" "$work"
  for layer in "$VODKA" "$runtimes" "$MODS"; do
    [[ -d $layer ]] || continue
    (cd "$layer" && find . -type d ! -path './.seed*' -print0) |
      (cd "$upper" && xargs -0 mkdir -p)
  done
  while IFS= read -r -d '' file; do
    rel=${file#"$MODS/.seed/"}
    [[ -e $upper/$rel ]] || install -D -m 644 "$file" "$upper/$rel"
  done < <(find "$MODS/.seed" -type f -print0)
  layers+=(--overlay-src "$MODS")
  args+=("${layers[@]}" --overlay "$upper" "$work" "$app")
  # VISE starts as an xinput1_4.dll beside vodka.exe; Wine must prefer it.
  args+=(--setenv WINEDLLOVERRIDES "xinput1_4=n,b")
elif ((${#layers[@]} > 2)); then
  args+=("${layers[@]}" --ro-overlay "$app")
else
  args+=(--ro-bind "$VODKA" "$app")
fi
# Windows paths can't hold every Linux name (a drive label with "|"), so the
# game gets a plain path.
if ((rw_game)); then
  args+=(--bind "$GAME_DIR" "$game_mount")
else
  args+=(--ro-bind "$GAME_DIR" "$game_mount")
fi
for dev in /dev/nvidia* /dev/hidraw*; do # NVIDIA GPU; DualSense/DualShock features
  if [[ -e $dev ]]; then args+=(--dev-bind "$dev" "$dev"); fi
done
if [[ -n ${WAYLAND_DISPLAY:-} && -S $run/$WAYLAND_DISPLAY ]]; then
  args+=(--ro-bind "$run/$WAYLAND_DISPLAY" "$run/$WAYLAND_DISPLAY" --setenv WAYLAND_DISPLAY "$WAYLAND_DISPLAY")
fi
if [[ -n ${DISPLAY:-} ]]; then # Wine draws through X11 (XWayland)
  args+=(--setenv DISPLAY "$DISPLAY")
  if [[ -n ${XAUTHORITY:-} && -f $XAUTHORITY ]]; then
    args+=(--ro-bind "$XAUTHORITY" "$run/.Xauthority" --setenv XAUTHORITY "$run/.Xauthority")
  fi
fi
if [[ -S $run/pipewire-0 ]]; then args+=(--ro-bind "$run/pipewire-0" "$run/pipewire-0"); fi
if [[ -S $run/pulse/native ]]; then args+=(--dir "$run/pulse" --ro-bind "$run/pulse/native" "$run/pulse/native"); fi

# Only VODKA's own settings, plus Steam's game ID: gamescope uses it to focus
# the game's window in Game Mode.
while IFS='=' read -r name _; do
  case $name in
    LARP_* | VODKA_* | VKD3D_* | DXVK_* | PROTON_* | GAMEID | SteamGameId | SteamAppId | SteamOverlayGameId | GAMESCOPE_WAYLAND_DISPLAY)
      args+=(--setenv "$name" "${!name}")
      ;;
  esac
done < <(env)

# Network: none (a network namespace of its own with nothing in it), or
# the game's own Mullvad tunnel. DNS goes to Mullvad's resolver in the tunnel.
net=(--unshare-net)
pre=()
if [[ $NET == mullvad ]]; then
  [[ -x $PASTA && -x $VPN_UP && -f $RESOLV ]] || die "NET=mullvad needs PASTA, VPN_UP and RESOLV"
  vpn_conf="$here/mullvad-wg.json"
  [[ -f $vpn_conf ]] || die "no Mullvad tunnel for the game yet: run vodka-vpn-setup once"
  # /etc/resolv.conf is a link (to systemd-resolved's file): bwrap can only
  # mount on what it points to.
  net=(--uid "$(id -u)" --gid "$(id -g)" --ro-bind "$RESOLV" "$(realpath -m /etc/resolv.conf)")
  pre=("$PASTA" --config-net --quiet --ipv4-only --no-map-gw
    --tcp-ports none --udp-ports none --tcp-ns none --udp-ns none
    -- "$VPN_UP" "$vpn_conf" "$run/vodka-vpn.json" --)
fi
args+=("${net[@]}")

if [[ $mode == launcher ]]; then
  args+=(--setenv WEBKIT_DISABLE_DMABUF_RENDERER 1)
  exec "${pre[@]}" bwrap "${args[@]}" --chdir "$app" "$LAUNCHER_RUNTIME/bin/vodka-launcher-runtime" \
    -c "exec $app/vodka-launcher-native"
fi
if ((shell)); then
  exec "${pre[@]}" bwrap "${args[@]}" --chdir "$HOME" bash
fi
if ((play)); then
  # shellcheck disable=SC2086 # VODKA_GAME_ARGS holds several arguments
  set -- -- --console "${VODKA_CONSOLE:-series-s}" -- ${VODKA_GAME_ARGS:-}
  # gamemode (performance CPU governor, priority) while the game runs: it
  # registers this process from outside the sandbox, where its service is.
  # Registered by PID (this process becomes pasta/bwrap): gamemoderun's
  # LD_PRELOAD would reach pasta and vpn-up.sh and break bwrap's uid map.
  gamemoded -r$$ >/dev/null 2>&1 || true
  exec "${pre[@]}" bwrap "${args[@]}" --chdir "$app" bash "$app/linux/$script" "$@"
fi
exec "${pre[@]}" bwrap "${args[@]}" --chdir "$app" bash "$app/linux/$script" "$@"
