# Roblox Studio's own MCP server (StudioMCP.exe, shipped with Studio) for
# Claude Code and other AI tools. Studio runs in Wine inside the Vinegar
# Flatpak; this starts StudioMCP.exe *inside that same sandbox*
# (`flatpak enter`), because Studio connects to it over a local WebSocket and
# from a second sandbox (`flatpak run`) that connection hangs and the AI sees
# no tools (vinegarhq/vinegar#1013).
#
# Speaks MCP on stdin/stdout. Starts Studio if it isn't running yet. In
# Studio, turn on Assistant → ⋯ → Manage MCP Servers → "Enable Studio as MCP
# server" once; the tools show up as soon as Studio connects.
#
# Environment: APP (Flatpak id), DATA (Vinegar's data folder, outside the sandbox).

# The Vinegar sandbox Studio runs in. A sandbox can outlive Studio (a
# process still inside it), so the one with Studio wins; else any.
instance() {
  local all inst
  all=$(flatpak ps --columns=instance,application | awk -v app="$APP" '$2 == app { print $1 }')
  for inst in $all; do
    if flatpak enter "$inst" sh -c 'grep -qs "[R]obloxStudioBeta" /proc/[0-9]*/cmdline' 2>/dev/null; then
      echo "$inst"
      return
    fi
  done
  echo "$all" | head -n 1
}

if ! pgrep -f 'RobloxStudioBeta\.exe' >/dev/null; then
  echo "roblox-studio-mcp: starting Roblox Studio" >&2
  setsid flatpak run --command=vinegar "$APP" >/dev/null 2>&1 </dev/null &
  # Studio itself, not only its sandbox (Vinegar may still be updating it).
  for _ in $(seq 45); do
    pgrep -f 'RobloxStudioBeta\.exe' >/dev/null && break
    sleep 1
  done
fi
inst=$(instance)
if [ -z "$inst" ]; then
  echo "roblox-studio-mcp: Vinegar didn't start; open Roblox Studio and reconnect (/mcp)" >&2
  exit 1
fi

# The newest Studio version that ships the MCP server. Vinegar keeps one
# folder per Studio version and downloads it on first launch.
studio=""
for dir in "$DATA"/versions/*/; do
  if [ -e "$dir/StudioMCP.exe" ] && { [ -z "$studio" ] || [ "$dir" -nt "$studio" ]; }; then
    studio=$dir
  fi
done
if [ -z "$studio" ]; then
  echo "roblox-studio-mcp: no StudioMCP.exe yet; let Vinegar finish installing Studio, then reconnect (/mcp)" >&2
  exit 1
fi
# `flatpak enter` starts with an almost empty environment: give Wine the
# same folders Vinegar uses inside the sandbox.
sandbox="$HOME/.var/app/$APP"
run=(
  env
  HOME="$HOME"
  XDG_CACHE_HOME="$sandbox/cache"
  XDG_CONFIG_HOME="$sandbox/config"
  XDG_DATA_HOME="$sandbox/data"
  WINEPREFIX="$DATA/prefixes/studio"
  WINEDEBUG=-all
  "$DATA/kombucha/bin/wine" "${studio}StudioMCP.exe"
)

# Several agents at once (Claude Code, Codex, ...): the first StudioMCP.exe
# becomes the host Studio connects to (port 13469) and every later one
# relays through it, so when the agent that started first quits, the others
# lose Studio. A keeper host with no agent attached therefore starts first:
# every agent's StudioMCP is then a relay, and agents come and go freely.
# Its input stays open only while Studio runs in the sandbox: when Studio
# closes (or never starts within 3 minutes), the input ends, the keeper
# exits and the sandbox can close too.
if ! ss -Hltn 'sport = :13469' | grep -q .; then
  # shellcheck disable=SC2016 # the $ belong to the inner sh
  setsid flatpak enter "$inst" sh -c '
    studio() { grep -qs "[R]obloxStudioBeta" /proc/[0-9]*/cmdline; }
    { i=0; until studio || [ $i -ge 90 ]; do sleep 2; i=$((i + 1)); done
      while studio; do sleep 5; done; } | exec "$@"' keeper "${run[@]}" \
    >/dev/null 2>&1 </dev/null &
  for _ in $(seq 40); do
    ss -Hltn 'sport = :13469' | grep -q . && break
    sleep 0.25
  done
fi

exec flatpak enter "$inst" "${run[@]}"
