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
  ${bold}update${reset}     take the latest configuration from GitHub, update all inputs (nixpkgs, kernel, ...) and switch
  ${bold}sync${reset}       take the latest configuration from GitHub and switch (download only:
             your machine folder, hosts/$HOST, never leaves this computer)
  ${bold}edit${reset}       edit this machine's settings, then switch
  ${bold}doctor${reset}     check security and health (Secure Boot, encryption, DNS, ...)
  ${bold}clean${reset}      delete old generations and unused packages

  ${bold}security${reset}   security layers and the alerts of the last 7 days
  ${bold}scan${reset} [dir]  scan a folder for malware (default: your home)
  ${bold}snapshots${reset}  list snapshots of /home (files are in /home/.snapshots)
  ${bold}backup${reset} ... offline backups: status, now, prepare DEVICE, password, open, close
  ${bold}windows${reset}    reboot into Windows once
  ${bold}x86sim${reset} ...  Apple's iOS Simulator in its own container (x86sim help)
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
  if systemctl is-active --quiet nftables || systemctl is-active --quiet firewall; then ok "Firewall" "inbound: active"; else bad "Firewall" "inbound: inactive"; fi
  if resolvectl status 2>/dev/null | grep -q '+DNSOverTLS'; then
    ok "Encrypted DNS" "$(resolvectl status 2>/dev/null | awk -F': ' '/Current DNS Server/ {print $2; exit}')"
  else
    bad "Encrypted DNS" "DNS-over-TLS is not active"
  fi

  security_rows

  echo "${bold}Backups${reset}"
  backup_rows

  echo "${bold}Maintenance${reset}"
  next=$(systemctl list-timers nixos-upgrade.timer --no-legend 2>/dev/null | awk '{print $1, $2, $3}')
  if [ -n "$next" ]; then ok "Auto-upgrade" "next: $next"; else meh "Auto-upgrade" "disabled"; fi
  ok "Generations" "$(find /nix/var/nix/profiles -maxdepth 1 -name 'system-*-link' | wc -l) kept"
  if command -v scxctl >/dev/null; then ok "CPU scheduler" "$(scxctl get 2>/dev/null || echo unknown)"; fi
}

# unit_row LABEL UNIT DETAIL: shown only when the unit is part of this system.
unit_row() {
  systemctl cat "$2" >/dev/null 2>&1 || return 0
  if systemctl is-active --quiet "$2"; then ok "$1" "$3"; else bad "$1" "$2 is not running"; fi
}

security_rows() {
  if [ "$(cat /sys/module/apparmor/parameters/enabled 2>/dev/null)" = Y ]; then ok "AppArmor" "enabled"; else meh "AppArmor" "off"; fi
  unit_row "App firewall" opensnitchd.service "OpenSnitch: asks before new connections"
  unit_row "Antivirus" clamav-daemon.service "ClamAV, signatures $(db_age)"
  unit_row "Real-time protection" clamav-clamonacc.service "on access: $(grep -h '^OnAccessIncludePath' /etc/clamav/clamd.conf 2>/dev/null | awk '{print $2}' | xargs -r -n1 basename | paste -sd' ' -)"
  unit_row "Intrusion detection" falco.service "Falco (eBPF)"
  unit_row "Alerts" dots-alert-watch.service "desktop notifications on"
}

db_age() {
  local f newest=""
  for f in /var/lib/clamav/daily.cvd /var/lib/clamav/daily.cld; do
    if [ -e "$f" ] && { [ -z "$newest" ] || [ "$f" -nt "$newest" ]; }; then newest=$f; fi
  done
  if [ -n "$newest" ]; then echo "from $(date -r "$newest" '+%F %H:%M')"; else echo "not downloaded yet"; fi
}

backup_rows() {
  local last
  if [ -e /etc/snapper/configs/home ]; then
    ok "Snapshots" "$(snapper -c home list --columns number 2>/dev/null | tail -n +3 | wc -l) of /home"
  fi
  systemctl cat restic-backups-offline.service >/dev/null 2>&1 || return 0
  if [ -e /var/lib/dots-backup/last-success ]; then
    last=$(cat /var/lib/dots-backup/last-success)
    if [ $(($(date +%s) - $(date -d "$last" +%s))) -gt $((7 * 86400)) ]; then
      meh "Offline backup" "last: ${last%%T*}, plug in the DOTS-BACKUP drive"
    else
      ok "Offline backup" "last: ${last%%T*}"
    fi
  else
    meh "Offline backup" "never: run 'dots backup prepare' with a USB drive"
  fi
}

cmd_security() {
  echo "${bold}Security${reset}"
  security_rows
  echo
  echo "${bold}Alerts, last 7 days${reset} ${dim}(all of them: journalctl -t dots-alert)${reset}"
  journalctl -t dots-alert --since -7d --no-pager -o short 2>/dev/null | tail -n 20 || true
  if [ -d /var/lib/clamav/quarantine ]; then
    echo
    echo "${bold}Quarantine${reset} ${dim}(/var/lib/clamav/quarantine)${reset}"
    sudo ls -lh /var/lib/clamav/quarantine | tail -n +2 || true
  fi
}

cmd_backup() {
  local dev=/dev/disk/by-label/DOTS-BACKUP mnt=/run/dots-backup
  case ${1:-status} in
    status) backup_rows ;;
    now)
      [ -e "$dev" ] || { echo "Plug in the DOTS-BACKUP drive first." >&2; exit 1; }
      sudo systemctl start --no-block restic-backups-offline.service
      echo "Backup started; a notification says when it's done."
      ;;
    prepare)
      local target=${2:-}
      [ -b "$target" ] || { echo "Usage: dots backup prepare /dev/sdX   (see: lsblk)" >&2; exit 1; }
      lsblk -o NAME,SIZE,MODEL,LABEL "$target"
      printf '%sEverything on %s will be erased.%s Type yes: ' "$red$bold" "$target" "$reset"
      read -r answer
      [ "$answer" = yes ] || exit 1
      sudo wipefs -a "$target"
      sudo mkfs.ext4 -F -L DOTS-BACKUP "$target"
      echo "Done. Unplug and plug it back in to run the first backup."
      ;;
    password) sudo cat /var/lib/dots-backup/password ;;
    open)
      [ -e "$dev" ] || { echo "Plug in the DOTS-BACKUP drive first." >&2; exit 1; }
      sudo install -d -m 0700 "$mnt"
      sudo mount -o ro,nosuid,nodev,noexec "$dev" "$mnt"
      echo "Mounted read-only. Browse with: sudo restic-offline snapshots / sudo restic-offline restore latest --target /tmp/restore --include /home/$USER/Documents"
      echo "Then: dots backup close"
      ;;
    close) sudo umount "$mnt" && echo "You can unplug the drive." ;;
    *)
      echo "Usage: dots backup [status|now|prepare DEVICE|password|open|close]" >&2
      exit 1
      ;;
  esac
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
    # The configuration from GitHub first (keeps hosts/$HOST), then the inputs.
    if [ -n "$SYNC" ]; then sudo "$SYNC"; fi
    sudo nix flake update --flake "$FLAKE"
    nh os switch "$FLAKE"
    ;;
  sync)
    if [ -z "$SYNC" ]; then
      echo "No repository is set (dotfiles.source.repository)." >&2
      exit 1
    fi
    sudo "$SYNC"
    nh os switch "$FLAKE"
    ;;
  edit)
    sudo "${EDITOR:-nano}" "$FLAKE/hosts/$HOST/default.nix"
    nh os switch "$FLAKE"
    ;;
  doctor) cmd_doctor ;;
  security) cmd_security ;;
  scan) clamdscan --multiscan --fdpass --infected "${2:-$HOME}" ;;
  snapshots) snapper -c home list ;;
  backup)
    shift
    cmd_backup "$@"
    ;;
  clean) nh clean all --keep-since 7d --keep 5 ;;
  windows) cmd_windows ;;
  x86sim)
    shift
    if ! command -v dots-x86sim >/dev/null; then
      echo "x86Sim needs dotfiles.features.apple and development." >&2
      exit 1
    fi
    exec dots-x86sim "$@"
    ;;
  help | -h | --help) usage ;;
  *)
    usage
    exit 1
    ;;
esac
