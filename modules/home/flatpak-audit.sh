# flatpak-audit: runs whenever Flatpak apps change. For each app installed
# since the last run, reads its effective permissions (after the sandbox
# overrides in apps/flatpak.nix) and notifies about the risky ones.
# DECLARED (set by the wrapper) lists the apps this configuration installs.

state=${XDG_STATE_HOME:-$HOME/.local/state}/dots/flatpak-known
mkdir -p "$(dirname "$state")"
touch "$state"

flatpak list --app --columns=application 2>/dev/null | sort -u >"$state.now"

comm -13 "$state" "$state.now" | while IFS= read -r app; do
  [ -n "$app" ] || continue
  [[ " $DECLARED " == *" $app "* ]] && continue # installed by the configuration

  perms=$(flatpak info --show-permissions "$app" 2>/dev/null || true)
  risks=()
  grep -Eq '^filesystems=.*(^|;|=)(host|host-os|home)(:rw)?(;|$)' <<<"$perms" && risks+=("your whole home or host filesystem")
  grep -Eq '^devices=.*(^|;|=)all(;|$)' <<<"$perms" && risks+=("all devices (camera, USB)")
  grep -Eq '^sockets=.*(^|;|=)x11(;|$)' <<<"$perms" && risks+=("X11, where it can read other windows' keystrokes")
  grep -Eq '^org\.freedesktop\.Flatpak=talk' <<<"$perms" && risks+=("running commands outside its sandbox")
  grep -Eq '^sockets=.*(^|;|=)(system-bus|session-bus)(;|$)' <<<"$perms" && risks+=("the whole system message bus")
  grep -Eq '^filesystems=.*(xdg-config/autostart|xdg-config/systemd|xdg-data/flatpak|\.local/share/flatpak|\.bashrc|\.profile|\.steam|\.local/share/Steam)(:rw|:create)?(;|$)' <<<"$perms" &&
    risks+=("folders that start programs outside its sandbox (autostart, Flatpak settings, shell startup, Steam)")
  grep -Eq '^org\.freedesktop\.systemd1=talk' <<<"$perms" && risks+=("starting services outside its sandbox")

  name=$(flatpak info "$app" 2>/dev/null | head -n1 | sed 's/ - .*//' || echo "$app")
  if [ "${#risks[@]}" -eq 0 ]; then
    notify-send --app-name=Security --icon=security-high "New app sandboxed: $name" \
      "Runs with the restricted sandbox and asks before going online."
  else
    body="It has access to: $(printf '%s, ' "${risks[@]}")"
    notify-send --urgency=normal --app-name=Security --icon=security-medium "New app with broad access: $name" \
      "${body%, }. Remove what it doesn't need in Flatseal."
  fi
done

mv "$state.now" "$state"
