# roblox-dev [project folder]: one button for Roblox work. Starts what runs in
# the background (Rojo, a fresh code graph), then opens:
#   main monitor:   | Roblox Studio 68% | the lead Claude Code chat 32% |
#   second monitor: Obsidian (the project's notes) in the bottom-left quarter
#   Blender, minimized: the agents model and animate in it (Blender MCP)
# The lead chat plans the work and hands it to several agents working in
# parallel (the project's `lead` skill). Studio, Blender and Obsidian are
# started only if they aren't running already (two Studio starts hang it).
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

running() { flatpak ps --columns=application | grep -qx "$1"; }
# Studio itself, not just a Vinegar sandbox (one can outlive Studio).
studio=1 blender=1 obsidian=1
pgrep -f 'RobloxStudioBeta\.exe' >/dev/null && studio=0
running org.blender.Blender && blender=0
running md.obsidian.Obsidian && obsidian=0

# One-time placement requests for the window-placement GNOME extension, used
# up by the next matching window. Studio gets two: its splash takes the first.
now=$(($(date +%s) * 1000))
req() { # class seconds monitor x y width height minimize
  printf '{"class":"%s","expires":%s,"connector":"%s","x":%s,"y":%s,"width":%s,"height":%s,"minimize":%s}' \
    "$1" "$((now + $2 * 1000))" "$3" "$4" "$5" "$6" "$7" "$8"
}
requests=$(req org.gnome.Ptyxis 30 primary 0.68 0 0.32 1 false)
if [ "$studio" = 1 ]; then
  r=$(req robloxstudiobeta.exe 180 primary 0 0 0.68 1 false)
  requests="$requests,$r,$r"
fi
[ "$blender" = 1 ] && requests="$requests,$(req blender 60 primary 0 0 1 1 true)"
[ "$obsidian" = 1 ] && requests="$requests,$(req md.obsidian.Obsidian 60 secondary 0 0.5 0.5 0.5 false)"
printf '[%s]\n' "$requests" >"$XDG_RUNTIME_DIR/window-placement-once.json"

if [ "$studio" = 1 ]; then
  placefile="$project/notes/place/game.rbxl"
  if [ -f "$placefile" ]; then
    setsid flatpak run --command=vinegar --file-forwarding org.vinegarhq.Vinegar @@ "$placefile" @@ \
      >"$logs/studio.log" 2>&1 </dev/null &
  else
    setsid flatpak run --command=vinegar org.vinegarhq.Vinegar >"$logs/studio.log" 2>&1 </dev/null &
  fi
fi
if [ "$blender" = 1 ]; then
  setsid flatpak run org.blender.Blender >"$logs/blender.log" 2>&1 </dev/null &
fi
if [ "$obsidian" = 1 ]; then
  setsid flatpak run md.obsidian.Obsidian >"$logs/obsidian.log" 2>&1 </dev/null &
fi

setsid ptyxis --new-window --title="Roblox lead" --working-directory="$project" -- \
  claude --append-system-prompt "You are the lead agent of this project, started from the Roblox Development button. Load the lead skill (skills/lead/SKILL.md) now and follow it for the whole session." \
  >/dev/null 2>&1 </dev/null &
