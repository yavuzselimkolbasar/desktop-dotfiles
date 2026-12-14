# iphone-screen [PHONE]: just a simulated phone's screen, in its own window
# sized to the phone (iphone-screen.html, $PAGE). Starts x86Sim if needed.
# PHONE defaults to iphone-18-pro.
phone=${1:-iphone-18-pro}
hub=http://127.0.0.1:7380
tokens="$HOME/.local/share/x86sim-sandbox/.config/x86sim/serve-tokens.json"

curl -s -o /dev/null --max-time 2 "$hub" || dots x86sim start >/dev/null

# A local page isn't "this computer" to the hub: it needs the hub's own token.
token=$(jq -r 'map(select(.role == "control" and .expires == null))[0].token' "$tokens")

# The phone's screen in points (402x874 for an iPhone 18 Pro): the window's size.
size=$(curl -s "$hub/api/phones" | jq -r --arg p "$phone" \
  '.phones[] | select(.id == $p or .id == "device-a64-" + $p or (.id | endswith("-" + $p))) | "\(.pt[0] | floor)x\(.pt[1] | floor)"' | head -n 1)
size=${size:-402x874}

exec brave-origin --app="file://$PAGE?phone=$phone&pt=$size#t=$token" \
  --window-size="${size%x*},$((${size#*x} + 40))"
