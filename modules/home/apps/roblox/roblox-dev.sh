# roblox-dev [project folder]: one button for Roblox work. Starts what runs in
# the background (Rojo, a fresh code graph), then shows only two windows side
# by side on the main monitor:
#   | Roblox Studio 68% | the lead Claude Code chat 32% |
# The lead chat plans the work and hands it to several agents working in
# parallel (the project's `lead` skill). Studio is started only if it isn't
# running already: two starts at once hang it.
project=$(realpath "${1:-$HOME/Projects/roblox-studio-game}")
if [ ! -f "$project/default.project.json" ]; then
  echo "roblox-dev: $project is not a Rojo project (no default.project.json)" >&2
  exit 1
fi
logs="${XDG_RUNTIME_DIR:?}/roblox-dev"
mkdir -p "$logs"

# Background tools, each started once.
if ! ss -Hltn 'sport = :34872' | grep -q .; then # Rojo's port: Studio's Rojo plugin connects here
  (cd "$project" && setsid rojo serve >"$logs/rojo.log" 2>&1 </dev/null &)
fi
(cd "$project" && setsid graphify update . >"$logs/graphify.log" 2>&1 </dev/null &)

# One-time placement requests for the window-placement GNOME extension. Studio
# gets two: its splash window takes the first, its main window the second.
now=$(($(date +%s) * 1000))
place() { # match-key match-value seconds x width
  printf '{"%s":"%s","expires":%s,"connector":"primary","x":%s,"y":0,"width":%s,"height":1}' \
    "$1" "$2" "$((now + $3 * 1000))" "$4" "$5"
}
studio_running=0
# Studio itself, not just a Vinegar sandbox (one can outlive Studio).
if pgrep -f 'RobloxStudioBeta\.exe' >/dev/null; then studio_running=1; fi
requests="$(place class org.gnome.Ptyxis 30 0.68 0.32)"
if [ "$studio_running" = 0 ]; then
  studio=$(place class robloxstudiobeta.exe 180 0 0.68)
  requests="$requests,$studio,$studio"
fi
printf '[%s]\n' "$requests" >"$XDG_RUNTIME_DIR/window-placement-once.json"

if [ "$studio_running" = 0 ]; then
  placefile="$project/notes/place/game.rbxl"
  if [ -f "$placefile" ]; then
    setsid flatpak run --command=vinegar --file-forwarding org.vinegarhq.Vinegar @@ "$placefile" @@ \
      >"$logs/studio.log" 2>&1 </dev/null &
  else
    setsid flatpak run --command=vinegar org.vinegarhq.Vinegar >"$logs/studio.log" 2>&1 </dev/null &
  fi
fi

setsid ptyxis --new-window --title="Roblox lead" --working-directory="$project" -- \
  claude --append-system-prompt "You are the lead agent of this project, started from the Roblox Development button. Load the lead skill (skills/lead/SKILL.md) now and follow it for the whole session." \
  >/dev/null 2>&1 </dev/null &
