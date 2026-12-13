# dots-alert URGENCY TITLE BODY
# Logs a security event (journalctl -t dots-alert) and shows it as a desktop
# notification to the main user if they are logged in. Must run as root.
# USER_NAME is set by the wrapper in alerts.nix.

urgency=${1:?urgency: low, normal or critical}
title=${2:?title}
body=${3:-}

case $urgency in
  critical) priority=crit ;;
  normal) priority=warning ;;
  *) priority=notice ;;
esac
logger -t dots-alert -p "auth.$priority" -- "$title: $body"

uid=$(id -u "$USER_NAME" 2>/dev/null) || exit 0

# The body can carry file names and command lines chosen by malware: shown as
# plain text, never as notification markup.
body=${body//&/'&amp;'}
body=${body//</'&lt;'}
body=${body//>/'&gt;'}
bus=/run/user/$uid/bus
[ -S "$bus" ] || exit 0

runuser -u "$USER_NAME" -- env DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" \
  notify-send --urgency="$urgency" --app-name=Security --icon=security-high "$title" "$body" || true
