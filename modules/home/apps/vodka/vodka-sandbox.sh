# vodka-sandbox: VODKA (an Xbox Series title from your own game files, through
# Proton) inside a bubblewrap sandbox. Inside it the program sees only:
#   - the read-only system (/nix/store, /etc) and the GPU driver
#   - GPU, controller and sound devices, the display and PipeWire sockets
#   - VODKA (+ your imported runtimes) at /opt/vodka and the game at
#     /run/media/vodka-game, both read-only
#   - a private home: ~/$DATA_DIR/home (Proton prefix, saves, caches)
# No network, no D-Bus, keyring or SSH/GPG agents, none of your own files.
#
# Set by Nix (modules/home/apps/vodka): VODKA, LAUNCHER_RUNTIME, SETTINGS,
# SHORTCUTS, UMU, PROTON_GE, GAME_DIR, DATA_DIR, GAME_NAME.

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
  exit 1
}

# Steam starts shortcuts with its own PATH and its overlay preloaded; the
# sandbox starts from a clean environment anyway.
unset LD_PRELOAD
: "${USER:=$(id -un)}"
export PATH="$PATH:/run/wrappers/bin:/run/current-system/sw/bin"

here="$HOME/$DATA_DIR"
sandbox_home="$here/home"
runtimes="$here/runtimes"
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
  --unshare-user --unshare-pid --unshare-uts --unshare-cgroup-try --unshare-net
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
if [[ -d $runtimes ]] && [[ -n $(ls -A "$runtimes") ]]; then
  args+=(--overlay-src "$VODKA" --overlay-src "$runtimes" --ro-overlay "$app")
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

if [[ $mode == launcher ]]; then
  args+=(--setenv WEBKIT_DISABLE_DMABUF_RENDERER 1)
  exec bwrap "${args[@]}" --chdir "$app" "$LAUNCHER_RUNTIME/bin/vodka-launcher-runtime" \
    -c "exec $app/vodka-launcher-native"
fi
if ((shell)); then
  exec bwrap "${args[@]}" --chdir "$HOME" bash
fi
if ((play)); then
  # shellcheck disable=SC2086 # VODKA_GAME_ARGS holds several arguments
  set -- -- --console "${VODKA_CONSOLE:-series-s}" -- ${VODKA_GAME_ARGS:-}
  # gamemode (performance CPU governor, priority) while the game runs: it
  # registers this process from outside the sandbox, where its service is.
  exec gamemoderun bwrap "${args[@]}" --chdir "$app" bash "$app/linux/$script" "$@"
fi
exec bwrap "${args[@]}" --chdir "$app" bash "$app/linux/$script" "$@"
