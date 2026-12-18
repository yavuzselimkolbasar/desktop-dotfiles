# vodka-vpn-setup: a Mullvad WireGuard tunnel of the game's own.
#
#   vodka-vpn-setup          register a key for the game (with the account
#                            the Mullvad app is logged in to, or it asks for
#                            the account number) and pick a server
#   vodka-vpn-setup CC       pick a server in country CC (de, nl, se, us...)
#   vodka-vpn-setup --new-key  register a new key
#
# The key is a Mullvad "device" of its own (it shows in your account's device
# list), so the game's tunnel works whether or not the system's Mullvad is on.
# The result, with the private key, is ~/$DATA_DIR/mullvad-wg.json (mode 600).
# The account number is only sent to api.mullvad.net and never stored.
#
# Set by Nix: DATA_DIR.

api=https://api.mullvad.net
conf="$HOME/$DATA_DIR/mullvad-wg.json"
umask 077
mkdir -p "$HOME/$DATA_DIR"

die() {
  echo "vodka-vpn-setup: $*" >&2
  exit 1
}

new_key=0 country=
case ${1:-} in
  --new-key) new_key=1 ;;
  -h | --help)
    echo "Usage: vodka-vpn-setup [CC | --new-key]   (CC: country code, e.g. de)" >&2
    exit 0
    ;;
  "") ;;
  *) country=${1,,} ;;
esac

if ((new_key)) || [[ ! -f $conf ]]; then
  account=$(mullvad account get 2>/dev/null | sed -n 's/^Mullvad account:[[:space:]]*\([0-9]\{16\}\).*/\1/p')
  if [[ -z $account ]]; then
    read -rsp "Mullvad account number: " account
    echo >&2
  fi
  account=${account//[^0-9]/}
  [[ ${#account} -eq 16 ]] || die "an account number has 16 digits"
  token=$(jq -n --arg a "$account" '{account_number: $a}' |
    curl -fsS -m 30 -H 'Content-Type: application/json' --data-binary @- "$api/auth/v1/token" |
    jq -er .access_token) || die "login failed (wrong number, or no connection)"
  unset account
  private=$(wg genkey)
  public=$(wg pubkey <<<"$private")
  device=$(jq -n --arg k "$public" '{pubkey: $k, hijack_dns: false}' |
    curl -fsS -m 30 -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
      --data-binary @- "$api/accounts/v1/devices") ||
    die "could not add the key (an account has at most 5 devices: remove one at mullvad.net)"
  jq -n --arg k "$private" --argjson d "$device" \
    '{private_key: $k, address: $d.ipv4_address, device: $d.name}' >"$conf"
  echo "Registered as Mullvad device \"$(jq -r .device "$conf")\"." >&2
fi

[[ -n $country ]] || country=$(jq -r '.relay.location // "de-" | split("-")[0]' "$conf")
relays=$(curl -fsS -m 30 "$api/app/v1/relays") || die "could not load the server list"
relay=$(jq -c --arg c "$country-" '
  .locations as $loc
  | [.wireguard.relays[] | select(.active and (.location | startswith($c)))
     | {hostname, location, ip: .ipv4_addr_in, public_key, port: 51820,
        city: $loc[.location].city, country: $loc[.location].country}]
  | if length == 0 then empty else .[] end' <<<"$relays" | shuf -n 1)
[[ -n $relay ]] || die "no active Mullvad server in \"$country\""
jq --argjson r "$relay" '.relay = $r' "$conf" >"$conf.new" && mv "$conf.new" "$conf"
jq -r '"Server: \(.relay.hostname) (\(.relay.city), \(.relay.country))"' "$conf" >&2
