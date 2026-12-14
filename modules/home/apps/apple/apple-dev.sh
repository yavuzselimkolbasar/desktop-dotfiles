# apple-dev: one button for iOS work. Starts x86Sim, then opens VSCodium, the
# phone's screen and Claude Code side by side on the main monitor, all on the
# shared projects folder (~/Developer/x86sim):
#   | VSCodium 50% | iPhone 18% | Claude Code 32% |
# Claude Code's x86sim server stops x86Sim when that session ends.
dir="$HOME/Developer/x86sim"

# Started once here, so the windows don't each try to start it.
dots x86sim start || exit 1

# One-time placement requests for the window-placement GNOME extension: only
# the windows opened in the next 30 seconds take them.
expires=$(($(date +%s) * 1000 + 30000))
place() { # match-key match-value x width
  printf '{"%s":"%s","expires":%s,"connector":"primary","x":%s,"y":0,"width":%s,"height":1}' \
    "$1" "$2" "$expires" "$3" "$4"
}
requests="[$(place class codium 0 0.5),$(place title iPhone 0.5 0.18)"
if [ "$CLAUDE" = 1 ]; then
  requests="$requests,$(place class org.gnome.Ptyxis 0.68 0.32)"
fi
printf '%s]\n' "$requests" >"${XDG_RUNTIME_DIR:?}/window-placement-once.json"

codium "$dir" >/dev/null 2>&1 &
iphone-screen >/dev/null 2>&1 &
if [ "$CLAUDE" = 1 ]; then
  ptyxis --new-window --working-directory="$dir" -x claude >/dev/null 2>&1 &
fi
