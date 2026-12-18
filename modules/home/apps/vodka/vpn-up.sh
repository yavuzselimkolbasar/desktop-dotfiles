# vodka-vpn-up CONF STATUS -- COMMAND...
#
# Runs inside the network namespace pasta made for the sandbox (as root of
# its user namespace, so with no rights outside it). Brings up a Mullvad
# WireGuard tunnel from CONF (vpn-setup.sh) and leaves the namespace only two
# routes: the Mullvad server through pasta, and everything else into the
# tunnel. Nothing can reach the internet around the tunnel; if the tunnel
# is down, nothing gets out at all. The app firewall also only lets this
# pasta send WireGuard (UDP 51820).
#
# While COMMAND (the game's sandbox) runs, STATUS holds the tunnel's state
# as JSON, for the Mullvad switch in the quick settings. It is removed when
# the game ends.

conf=$1 status=$2
shift 2
[[ ${1:-} == -- ]] && shift

die() {
  echo "vodka-vpn: $*" >&2
  notify-send -a "Mullvad VPN" -i network-vpn-disabled-symbolic "GTA VI: no Mullvad tunnel" "$*" 2>/dev/null || true
  exit 1
}

field() { jq -er "$1" "$conf"; }
key=$(field .private_key) addr=$(field .address)
peer=$(field .relay.public_key) ip=$(field .relay.ip) port=$(field .relay.port)
city=$(field .relay.city) country=$(field .relay.country) host=$(field .relay.hostname)

# pasta's interface and gateway (the way to the host)
read -r gw dev < <(ip -4 route show default | awk '{print $3, $5; exit}')
[[ -n $gw && -n $dev ]] || die "no network from pasta"

ip link set lo up
ip link add wg-gta type wireguard
wg set wg-gta private-key /dev/stdin peer "$peer" endpoint "$ip:$port" \
  allowed-ips 0.0.0.0/0 persistent-keepalive 25 <<<"$key"
unset key
ip addr add "$addr" dev wg-gta
ip link set wg-gta mtu 1280 up
ip route flush dev "$dev"
ip route add "$gw" dev "$dev"
ip route add "$ip/32" via "$gw" dev "$dev"
ip route add default dev wg-gta

write_status() {
  jq -n --arg state "$1" --arg city "$city" --arg country "$country" \
    --arg server "$host" --argjson pid $$ \
    '{state: $state, city: $city, country: $country, server: $server, pid: $pid}' \
    >"$status.new" && mv "$status.new" "$status"
}
handshake() { wg show wg-gta latest-handshakes | awk '{print $2; exit}'; }

write_status connecting
trap 'rm -f "$status" "$status.new"' EXIT
for _ in $(seq 40); do
  (($(handshake) > 0)) && break
  sleep 0.5
done
(($(handshake) > 0)) || {
  write_status error
  sleep 3
  die "no answer from Mullvad ($host): check the account, or pick another server with vodka-vpn-setup CC"
}
write_status connected

# A handshake at least every two minutes while traffic flows (keepalive 25 s).
(
  while sleep 5; do
    age=$(($(date +%s) - $(handshake)))
    if ((age < 180)); then write_status connected; else write_status connecting; fi
  done
) &
watcher=$!
trap 'kill "$watcher" 2>/dev/null; rm -f "$status" "$status.new"' EXIT

"$@"
