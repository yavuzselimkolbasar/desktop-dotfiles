# x86Sim (Apple's iOS Simulator on Linux, github.com/x86sim/x86sim) in a
# container of its own. It sees only two folders of yours:
#   ~/.local/share/x86sim-sandbox  its home: x86Sim, iOS, devices (about 45 GB)
#   ~/Developer/x86sim             for exchanging builds (.app, .ipa), at the
#                                  same path inside
# Nothing else of your home (projects, SSH keys, browser data, documents) is
# visible, so the simulator can't change the code you open in your editor.
# Its network is its own (pasta): it reaches the internet but not the
# services on this computer's 127.0.0.1, and only its hub port is published.
#
# Set by Nix: GPU (intel/amd/nvidia), IMAGE_CONTEXT (folder with the
# Containerfile), IMAGE_TAG (changes when the Containerfile does).

name=dots-x86sim
sandbox="$HOME/.local/share/x86sim-sandbox"
shared="$HOME/Developer/x86sim"
image="localhost/dots-x86sim:$IMAGE_TAG"
hub="http://127.0.0.1:7380"
repo="x86sim/x86sim"

# Messages go to stderr: with `mcp`, stdout belongs to Claude Code.
say() { printf '%s\n' "$*" >&2; }

# x86Sim keeps itself updated at the first path; the second is the download
# that starts it the first time. Paths are the container's ($HOME = sandbox).
launcher() {
  if [ -x "$sandbox/.local/share/x86sim/x86sim.AppImage" ]; then
    echo "$HOME/.local/share/x86sim/x86sim.AppImage"
  else
    echo "$HOME/x86sim-first.AppImage"
  fi
}

# The first download: the official release only, checked against its SHA256SUMS.
download() {
  if [ -x "$sandbox/.local/share/x86sim/x86sim.AppImage" ] || [ -x "$sandbox/x86sim-first.AppImage" ]; then
    return
  fi
  say "Downloading x86Sim from github.com/$repo ..."
  local tmp release app sums file
  tmp=$(mktemp -d)
  release=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest")
  app=$(jq -r '.assets[] | select(.name | test("^x86sim-.*-x86_64\\.AppImage$")) | .browser_download_url' <<<"$release")
  sums=$(jq -r '.assets[] | select(.name == "SHA256SUMS") | .browser_download_url' <<<"$release")
  case $app in
    "https://github.com/$repo/releases/download/"*) ;;
    *)
      say "No x86Sim AppImage found in the latest official release."
      rm -rf "$tmp"
      exit 1
      ;;
  esac
  file=${app##*/}
  curl -fL --progress-bar -o "$tmp/$file" "$app"
  curl -fsSL -o "$tmp/SHA256SUMS" "$sums"
  if ! (cd "$tmp" && grep -E "[ *]$file\$" SHA256SUMS | sha256sum -c --quiet - >&2); then
    say "The download doesn't match the release's checksum: not using it."
    rm -rf "$tmp"
    exit 1
  fi
  install -m 0755 "$tmp/$file" "$sandbox/x86sim-first.AppImage"
  rm -rf "$tmp"
  say "Verified $file."
}

image() {
  if ! podman image exists "$image"; then
    say "Preparing the container (once, about a minute)..."
    podman build --quiet --tag "$image" "$IMAGE_CONTEXT" >/dev/null
  fi
}

running() {
  [ "$(podman inspect --format '{{.State.Running}}' "$name" 2>/dev/null)" = true ]
}

# Any HTTP answer counts: the hub may answer a page with "sign in" or an error.
serving() { curl -s -o /dev/null --max-time 2 "$hub"; }

# The settings the container is created with. A container made by an older
# version of this script (other folders, network or image) is replaced.
settings_id() {
  printf '%s\n' "$image" "$GPU" "$sandbox" "$shared" "v5" | sha256sum | cut -c1-16
}

current() {
  [ "$(podman inspect --format '{{index .Config.Labels "dots.settings"}}' "$name" 2>/dev/null)" = "$(settings_id)" ]
}

# The container, without starting x86Sim in it.
container() {
  mkdir -p "$sandbox" "$shared"
  download
  image
  if ! running || ! current; then
    podman rm --force "$name" >/dev/null 2>&1 || true
    local gpu
    case $GPU in
      nvidia) gpu=nvidia.com/gpu=all ;; # through the NVIDIA container toolkit
      *) gpu=/dev/dri ;;
    esac
    # Your user inside (not root), no capabilities, no privilege gain. The
    # hub is published on this computer's 127.0.0.1 only. OpenSnitch asks
    # once about "pasta", which carries the container's connections.
    # x86Sim listens on the container's own 127.0.0.1, but published ports
    # arrive at its network address: socat, the container's main process,
    # passes 7381 on to it. x86Sim then sees this computer's browser and
    # Claude Code as local, as if it ran outside (no token links needed).
    # --passwd-entry: you inside, by name, with this home (tools such as
    # rustup refuse to run when $HOME and the passwd home differ).
    podman run --detach --name "$name" --label "dots.settings=$(settings_id)" \
      --userns=keep-id --cap-drop=all --security-opt=no-new-privileges \
      --passwd-entry "$(id -un):*:$(id -u):$(id -g)::$HOME:/bin/bash" \
      --network=pasta --publish 127.0.0.1:7380:7381 --shm-size=2g \
      --device "$gpu" --device /dev/fuse \
      --volume "$sandbox:$HOME" --volume "$shared:$shared" \
      --volume /etc/localtime:/etc/localtime:ro \
      --env HOME="$HOME" --env APPIMAGE_EXTRACT_AND_RUN=1 \
      --workdir "$HOME" \
      "$image" socat TCP-LISTEN:7381,fork,reuseaddr TCP:127.0.0.1:7380 >/dev/null
  fi
}

start() {
  container
  if ! serving; then
    # Its output goes to a file in its home: a detached exec has no other log.
    # shellcheck disable=SC2016 # expanded inside the container
    podman exec --detach "$name" sh -c 'exec "$0" serve >"$HOME/x86sim.log" 2>&1' "$(launcher)" >/dev/null
    for i in $(seq 180); do
      serving && return
      sleep 1
      # Stopped already (checked after it had time to unpack): no point
      # waiting the full 3 minutes.
      if [ "$i" -gt 15 ] && ! podman exec "$name" pgrep -f -- " serve" >/dev/null 2>&1; then
        break
      fi
    done
    serving && return
    say "x86Sim didn't start. Its last messages ($sandbox/x86sim.log):"
    tail -n 30 "$sandbox/x86sim.log" >&2 2>/dev/null || say "(no output)"
    exit 1
  fi
}

usage() {
  cat >&2 <<EOF
dots x86sim — Apple's iOS Simulator, in its own container

  open        start it and open the hub in your browser (default)
  start       start it, nothing else
  mcp         MCP server for Claude Code ("x86sim" in the Apple folders);
              stops x86Sim when the last Claude Code session using it ends
  cli ARGS    run an x86sim command inside, e.g. cli device models
  shell       a shell inside the container
  logs        the container's output
  stop        stop it (devices and downloads are kept)
  delete      remove it and everything it downloaded (about 45 GB)

Its files: $sandbox
Shared with it (put builds here): $shared
EOF
}

case ${1:-open} in
  open)
    start
    say "x86Sim is running: $hub"
    xdg-open "$hub" >/dev/null 2>&1 &
    ;;
  start)
    start
    say "x86Sim is running: $hub"
    ;;
  mcp)
    start
    # Not exec'd: when Claude Code ends the session (closes the connection),
    # x86Sim is stopped too, unless another session still uses it. It only
    # runs while you work on Apple things.
    podman exec --interactive "$name" "$(launcher)" mcp || true
    if ! podman exec "$name" pgrep -f -- "x86sim[^ ]* mcp$" >/dev/null 2>&1; then
      podman stop --time 10 "$name" >/dev/null 2>&1 || true
    fi
    ;;
  cli)
    shift
    start
    if [ -t 0 ]; then tty=(--tty); else tty=(); fi
    exec podman exec --interactive "${tty[@]}" "$name" "$(launcher)" "$@"
    ;;
  shell)
    container # works even when x86Sim itself fails to start
    exec podman exec --interactive --tty "$name" bash
    ;;
  logs) tail -n 200 "$sandbox/x86sim.log" 2>/dev/null || say "No log yet: start it with 'dots x86sim'." ;;
  stop) podman stop --time 10 "$name" >/dev/null && say "Stopped." ;;
  delete)
    read -r -p "Delete x86Sim, its iOS downloads and every simulated device? Type yes: " answer
    if [ "$answer" = yes ]; then
      podman rm --force "$name" >/dev/null 2>&1 || true
      podman image rm --force "$image" >/dev/null 2>&1 || true
      find "$sandbox" -mindepth 1 -delete
      say "Deleted. $shared was not touched."
    fi
    ;;
  help | -h | --help) usage ;;
  *)
    usage
    exit 1
    ;;
esac
