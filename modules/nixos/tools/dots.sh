# dots: one command for day-to-day system tasks.
# Packaged with writeShellApplication (adds shebang and `set -euo pipefail`).
# FLAKE and HOST are exported by the wrapper in default.nix.

bold=$'\e[1m'
dim=$'\e[2m'
green=$'\e[32m'
yellow=$'\e[33m'
red=$'\e[31m'
reset=$'\e[0m'

ok() { printf '  %s✔%s %-22s %s\n' "$green" "$reset" "$1" "$2"; }
bad() { printf '  %s✘%s %-22s %s\n' "$red" "$reset" "$1" "$2"; }
meh() { printf '  %s•%s %-22s %s\n' "$yellow" "$reset" "$1" "$2"; }

usage() {
  cat <<EOF
${bold}dots${reset} — manage this NixOS system ${dim}(config: $FLAKE, host: $HOST)${reset}

  ${bold}switch${reset}     apply the configuration now
  ${bold}boot${reset}       apply it on the next reboot
  ${bold}update${reset}     update all inputs (nixpkgs, kernel, ...) and switch
  ${bold}edit${reset}       edit this machine's settings, then switch
  ${bold}doctor${reset}     check security and health (Secure Boot, encryption, DNS, ...)
  ${bold}clean${reset}      delete old generations and unused packages
  ${bold}windows${reset}    reboot into Windows once
  ${bold}help${reset}       show this help
EOF
}

cmd_doctor() {
  echo "${bold}System${reset}"
  ok "Host" "$HOST ($(uname -r))"
  failed=$(systemctl --failed --no-legend --plain | awk '{print $1}' | paste -sd' ' -)
  if [ -z "$failed" ]; then ok "Services" "none failed"; else bad "Services" "failed: $failed"; fi

  echo "${bold}Security${reset}"
  sb=$(bootctl status 2>/dev/null | awk -F': ' '/Secure Boot:/ {print $2; exit}')
  case $sb in
    enabled*) ok "Secure Boot" "$sb" ;;
    *setup*) meh "Secure Boot" "setup mode: reboot to enroll keys, then enable it in firmware" ;;
    *) meh "Secure Boot" "${sb:-unknown} (see README: enrolling keys)" ;;
  esac
  if lsblk -no TYPE | grep -qx crypt; then ok "Disk encryption" "LUKS active"; else meh "Disk encryption" "no encrypted volume"; fi
  if [ -e /dev/tpmrm0 ]; then ok "TPM" "available"; else meh "TPM" "not found"; fi
  if systemctl is-active --quiet firewall; then ok "Firewall" "active"; else bad "Firewall" "inactive"; fi
  if resolvectl status 2>/dev/null | grep -q '+DNSOverTLS'; then
    ok "Encrypted DNS" "$(resolvectl status 2>/dev/null | awk -F': ' '/Current DNS Server/ {print $2; exit}')"
  else
    bad "Encrypted DNS" "DNS-over-TLS is not active"
  fi

  echo "${bold}Maintenance${reset}"
  next=$(systemctl list-timers nixos-upgrade.timer --no-legend 2>/dev/null | awk '{print $1, $2, $3}')
  if [ -n "$next" ]; then ok "Auto-upgrade" "next: $next"; else meh "Auto-upgrade" "disabled"; fi
  ok "Generations" "$(find /nix/var/nix/profiles -maxdepth 1 -name 'system-*-link' | wc -l) kept"
  if command -v scxctl >/dev/null; then ok "CPU scheduler" "$(scxctl get 2>/dev/null || echo unknown)"; fi
}

cmd_windows() {
  bootnum=$(efibootmgr | grep -i "Windows Boot Manager" | grep -oP '^Boot\K[0-9A-Fa-f]{4}' | head -n1 || true)
  if [ -z "$bootnum" ]; then
    echo "Windows Boot Manager not found." >&2
    exit 1
  fi
  /run/wrappers/bin/pkexec efibootmgr --bootnext "$bootnum" >/dev/null
  systemctl reboot
}

case ${1:-help} in
  switch) nh os switch "$FLAKE" ;;
  boot) nh os boot "$FLAKE" ;;
  update)
    sudo nix flake update --flake "$FLAKE"
    nh os switch "$FLAKE"
    ;;
  edit)
    sudo "${EDITOR:-nano}" "$FLAKE/hosts/$HOST/default.nix"
    nh os switch "$FLAKE"
    ;;
  doctor) cmd_doctor ;;
  clean) nh clean all --keep-since 7d --keep 5 ;;
  windows) cmd_windows ;;
  help | -h | --help) usage ;;
  *)
    usage
    exit 1
    ;;
esac
