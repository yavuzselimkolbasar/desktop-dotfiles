# Automated installer for this flake. Packaged with writeShellApplication,
# which adds the shebang and `set -euo pipefail`.

SRC=/etc/dotfiles
WORK=/tmp/dotfiles
MNT=/mnt
LOG=/tmp/dotfiles-install.log
KEYFILE=/tmp/disk-password

bold=$'\e[1m'
red=$'\e[31m'
green=$'\e[32m'
yellow=$'\e[33m'
reset=$'\e[0m'

info() { printf '%s==>%s %s\n' "$green$bold" "$reset" "$*"; }
warn() { printf '%s!!%s  %s\n' "$yellow$bold" "$reset" "$*" >&2; }
die() {
  printf '%sError:%s %s\n' "$red$bold" "$reset" "$*" >&2
  exit 1
}

cleanup() {
  [ -e "$KEYFILE" ] && shred -u "$KEYFILE" 2>/dev/null || true
}
trap cleanup EXIT

on_error() {
  echo
  printf '%sInstallation failed.%s Full log: %s\n' "$red$bold" "$reset" "$LOG"
}
trap on_error ERR

# ask "Question" "default"  -> prints the answer
ask() {
  local reply
  if [ -n "${2:-}" ]; then
    read -r -p "$1 [$2]: " reply
    reply=${reply:-$2}
  else
    read -r -p "$1: " reply
  fi
  printf "%s" "$reply"
}

# ask_yn "Question" y|n  -> returns 0 for yes
ask_yn() {
  local reply hint="[y/N]"
  [ "$2" = y ] && hint="[Y/n]"
  read -r -p "$1 $hint: " reply
  reply=${reply:-$2}
  [[ $reply =~ ^[Yy] ]]
}

# ask_secret "What" min_length  -> prints the secret
ask_secret() {
  local a b
  while true; do
    read -r -s -p "$1: " a
    echo >&2
    if [ "${#a}" -lt "$2" ]; then
      warn "Must be at least $2 characters."
      continue
    fi
    read -r -s -p "Repeat $1: " b
    echo >&2
    if [ "$a" != "$b" ]; then
      warn "They don't match, try again."
      continue
    fi
    break
  done
  printf "%s" "$a"
}


# ---------------------------------------------------------------------------
# Pre-flight
# ---------------------------------------------------------------------------
[ "$(id -u)" -eq 0 ] || die "Run as root: sudo dotfiles-install"
[ -d /sys/firmware/efi ] || die "Booted in legacy BIOS mode. Enable UEFI boot in your firmware settings and boot the USB again."
[ -d "$SRC" ] || die "Configuration not found at $SRC"

clear
cat <<EOF
${bold}NixOS desktop installer${reset}

This installs the GNOME desktop configuration from this ISO onto a disk.
${red}${bold}The disk you choose will be completely erased.${reset}

EOF

# ---------------------------------------------------------------------------
# Network
# ---------------------------------------------------------------------------
online() { curl --silent --head --max-time 8 https://cache.nixos.org >/dev/null; }

until online; do
  warn "No internet connection."
  echo "Wired networks connect automatically. For Wi-Fi, choose"
  echo "'Activate a connection' in the next screen, then quit it."
  read -r -p "Press Enter to open the network setup..." _
  nmtui || true
done
info "Internet connection OK"
echo

# ---------------------------------------------------------------------------
# Disk
# ---------------------------------------------------------------------------
boot_disk=""
if iso_src=$(findmnt -no SOURCE /iso 2>/dev/null); then
  boot_disk=$(lsblk -no PKNAME "$iso_src" 2>/dev/null | head -n1 || true)
fi

mapfile -t disks < <(lsblk -dpno NAME,TYPE,RO | awk '$2 == "disk" && $3 == 0 && $1 !~ /zram|loop/ { print $1 }' | grep -v "^/dev/${boot_disk:-none}\$" || true)
[ "${#disks[@]}" -gt 0 ] || die "No usable disk found."

echo "${bold}Disks:${reset}"
for i in "${!disks[@]}"; do
  d=${disks[$i]}
  printf '  %d) %-14s %8s  %s\n' "$((i + 1))" "$d" "$(lsblk -dno SIZE "$d")" "$(lsblk -dno MODEL "$d" | awk '{$1=$1};1')"
  parts=$(lsblk -no FSTYPE,LABEL "$d" | awk 'NR > 1 && $1 != "" { printf "%s%s ", $1, ($2 != "" ? "(" $2 ")" : "") }')
  if [ -n "$parts" ]; then printf '       contains: %s\n' "$parts"; fi
done
echo

while true; do
  choice=$(ask "Install to which disk? (number)" "1")
  if [[ $choice =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#disks[@]}" ]; then
    disk_dev=${disks[$((choice - 1))]}
    break
  fi
  warn "Pick a number from the list."
done

# Prefer a stable /dev/disk/by-id path over /dev/sdX or /dev/nvmeXn1.
disk_path=$disk_dev
for link in /dev/disk/by-id/*; do
  case $link in *-part[0-9]* | */nvme-eui.* | */wwn-*) continue ;; esac
  if [ "$(readlink -f "$link")" = "$disk_dev" ]; then
    disk_path=$link
    break
  fi
done

if lsblk -no FSTYPE "$disk_dev" | grep -qi ntfs; then
  warn "$disk_dev contains an NTFS (Windows) partition. It WILL be erased."
fi
echo

# ---------------------------------------------------------------------------
# Account & system
# ---------------------------------------------------------------------------
while true; do
  username=$(ask "Username" "")
  [[ $username =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && [ "$username" != root ] && break
  warn "Use lowercase letters, digits, '-' or '_' (not 'root')."
done
fullname=$(ask "Full name" "$username")
fullname=$(printf '%s' "$fullname" | tr -d '"\\$')
user_password=$(ask_secret "Password for $username" 1)

while true; do
  hostname=$(ask "Computer name (hostname)" "nixos")
  if [[ $hostname =~ ^[a-z][a-z0-9-]{0,62}$ ]] && [ "$hostname" != example ] && [ "$hostname" != installer ]; then
    break
  fi
  warn "Use lowercase letters, digits and '-' (not 'example' or 'installer')."
done

while true; do
  timezone=$(ask "Timezone (e.g. Europe/Istanbul, America/New_York)" "UTC")
  [ -f "/etc/zoneinfo/$timezone" ] && [[ $timezone =~ ^[A-Za-z0-9_+/-]+$ ]] && break
  warn "Unknown timezone."
done

while true; do
  keyboard=$(ask "Keyboard layout (us, tr, de, fr, ...)" "us")
  [[ $keyboard =~ ^[a-z]{2,8}$ ]] && break
  warn "Use a layout code such as us, tr or de."
done
keyboard_variant=$(ask "Keyboard variant (empty for default, e.g. intl, f)" "")
keyboard_variant=$(printf "%s" "$keyboard_variant" | tr -d "[:space:]")
[[ $keyboard_variant =~ ^[a-z0-9_]*$ ]] || keyboard_variant=""

locale=$(ask "Language/locale" "en_US.UTF-8")
[[ $locale =~ ^[A-Za-z_]+\.UTF-8$ ]] || locale="en_US.UTF-8"

echo
if ask_yn "Encrypt the disk (recommended)?" y; then
  encrypt=true
  disk_password=$(ask_secret "Disk encryption passphrase" 8)
else
  encrypt=false
fi

if ask_yn "Enable Secure Boot support (recommended)?" y; then
  secure_boot=true
else
  secure_boot=false
fi

nextdns=$(ask "NextDNS profile ID (empty = Quad9 encrypted DNS)" "")
nextdns=$(printf "%s" "$nextdns" | tr -d "[:space:]")
if [ -n "$nextdns" ]; then
  [[ $nextdns =~ ^[a-zA-Z0-9]+$ ]] || die "Invalid NextDNS profile ID."
  nextdns_nix="\"$nextdns\""
else
  nextdns_nix=null
fi

# ---------------------------------------------------------------------------
# Hardware detection
# ---------------------------------------------------------------------------
if grep -q AuthenticAMD /proc/cpuinfo; then cpu=amd; else cpu=intel; fi

gpu_lines=$(lspci -nn | grep -Ei 'vga|3d controller|display controller' || true)
nvidia_open=true
if grep -q '\[10de:' <<<"$gpu_lines"; then
  gpu=nvidia
  # Turing (RTX 20 / GTX 16, device id >= 0x1e00) and newer use the open modules.
  dev_id=$(grep -o '\[10de:[0-9a-f]\{4\}\]' <<<"$gpu_lines" | head -n1 | cut -c8-11)
  if [ -n "$dev_id" ] && [ $((16#$dev_id)) -lt $((16#1e00)) ]; then
    nvidia_open=false
  fi
elif grep -q '\[1002:' <<<"$gpu_lines"; then
  gpu=amd
else
  gpu=intel
fi

# x86-64-v3 (AVX2 etc.) gets the optimised CachyOS kernel build.
flags=$(grep -m1 '^flags' /proc/cpuinfo)
kernel=cachyos-latest
v3=true
for f in avx avx2 bmi1 bmi2 fma f16c movbe abm xsave; do
  grep -qw "$f" <<<"$flags" || v3=false
done
[ "$v3" = true ] && kernel=cachyos-latest-x86_64-v3

dual_boot=false
if efibootmgr 2>/dev/null | grep -qi "Windows Boot Manager"; then
  dual_boot=true
fi

state_version=$(nixos-version | grep -oE "^[0-9]{2}.[0-9]{2}")

# ---------------------------------------------------------------------------
# Confirm
# ---------------------------------------------------------------------------
clear
cat <<EOF
${bold}Summary${reset}

  Disk          $disk_dev  ($(lsblk -dno SIZE "$disk_dev" | awk '{$1=$1};1'), $(lsblk -dno MODEL "$disk_dev" | awk '{$1=$1};1'))
  Encryption    $encrypt
  Secure Boot   $secure_boot
  User          $username ($fullname)
  Hostname      $hostname
  Timezone      $timezone
  Keyboard      $keyboard ${keyboard_variant}
  Locale        $locale
  DNS           ${nextdns:-Quad9}
  Detected      CPU $cpu, GPU $gpu$([ "$gpu" = nvidia ] && echo " (open modules: $nvidia_open)"), kernel $kernel
  Windows       $([ "$dual_boot" = true ] && echo "found, 'dots windows' enabled" || echo "not found")
  Security      antivirus (real-time), app firewall, Falco, ransomware traps, honeypots, AppArmor
  Backups       hourly snapshots; offline backup to a USB drive labelled DOTS-BACKUP

${red}${bold}ALL DATA ON $disk_dev WILL BE DESTROYED.${reset}
EOF
read -r -p "Type ${bold}yes${reset} to continue: " confirm
[ "$confirm" = yes ] || die "Aborted, nothing was changed."

exec > >(tee -a "$LOG") 2>&1

# ---------------------------------------------------------------------------
# Generate this machine's configuration
# ---------------------------------------------------------------------------
info "Preparing configuration for '$hostname'"
rm -rf "$WORK"
# $SRC is a symlink into the read-only Nix store: dereference it (-L) and
# drop the store's read-only mode so the copy is writable.
mkdir -p "$WORK"
cp -rL --no-preserve=mode,ownership "$SRC/." "$WORK"
chmod -R u+w "$WORK"

host_dir="$WORK/hosts/$hostname"
mkdir -p "$host_dir"

cat >"$host_dir/default.nix" <<EOF
# Settings for this machine, written by the installer.
# Change something, then run: dots switch   (all options: docs/options.md)
{
  imports = [ ./hardware.nix ];

  dotfiles = {
    user = {
      name = "$username";
      fullName = "$fullname";
    };

    locale = {
      timezone = "$timezone";
      language = "$locale";
      keyboard = {
        layout = "$keyboard";
        variant = "$keyboard_variant";
      };
    };

    hardware = {
      cpu = "$cpu";
      gpu = "$gpu";
      nvidiaOpen = $nvidia_open;
    };

    kernel = "$kernel";

    disk = {
      device = "$disk_path";
      encrypt = $encrypt;
    };

    boot = {
      secureBoot = $secure_boot;
      windows = $dual_boot;
    };

    network.nextdnsProfile = $nextdns_nix;

    security = {
      antivirus = {
        enable = true;
        realtime = true; # scan Downloads, Desktop, Documents when opened
      };
      appFirewall = true; # OpenSnitch: ask before programs go online
      intrusionDetection = true; # Falco
      ransomwareTraps = true;
      honeypots = true; # fake secrets that catch info-stealers
      apparmor = true;
      sandboxFlatpaks = true;
    };

    backup = {
      snapshots = true; # hourly btrfs snapshots of /home
      offline.enable = true; # restic to a USB drive labelled DOTS-BACKUP
    };  };

  # The NixOS release this machine was installed with. Never change it.
  system.stateVersion = "$state_version";
}
EOF

nixos-generate-config --no-filesystems --show-hardware-config >"$host_dir/hardware.nix"

git -C "$WORK" init -q -b main
git -C "$WORK" add -A
git -C "$WORK" -c user.name=installer -c user.email=installer@localhost commit -q -m "Install $hostname"

# ---------------------------------------------------------------------------
# Partition, format, mount
# ---------------------------------------------------------------------------
info "Partitioning $disk_dev"
if [ "$encrypt" = true ]; then
  (
    umask 077
    printf '%s' "$disk_password" >"$KEYFILE"
  )
fi
umount -R "$MNT" 2>/dev/null || true
disko --mode destroy,format,mount --yes-wipe-all-disks --flake "$WORK#$hostname"
cleanup

# ---------------------------------------------------------------------------
# Install
# ---------------------------------------------------------------------------
info "Copying configuration to /etc/nixos"
mkdir -p "$MNT/etc"
rm -rf "$MNT/etc/nixos"
cp -a "$WORK" "$MNT/etc/nixos"
chown -R root:root "$MNT/etc/nixos"

info "Installing NixOS (this downloads a few GB and takes a while)"
nixos-install --flake "$MNT/etc/nixos#$hostname" --no-root-passwd --no-channel-copy

info "Setting the password for $username"
printf '%s:%s\n' "$username" "$user_password" | nixos-enter --root "$MNT" -c 'chpasswd'

cp "$LOG" "$MNT/var/log/dotfiles-install.log" 2>/dev/null || true
sync
umount -R "$MNT" || true

cat <<EOF

${green}${bold}Installation complete.${reset}

 - Remove the USB stick, then reboot.
$([ "$encrypt" = true ] && echo " - You'll be asked for the disk passphrase at every boot.")
$([ "$secure_boot" = true ] && echo " - Secure Boot: put the firmware in 'Setup Mode' (clear/reset keys), boot NixOS twice,
   then turn Secure Boot on. Keys are created and enrolled automatically.")
 - Your configuration lives in /etc/nixos (a git repo).
 - After logging in, run 'dots doctor' to check the system and 'dots help' for more.
 - Programs going online for the first time will ask for permission (OpenSnitch).
   Allow the ones you trust; your answers are remembered.

EOF
read -r -p "Press Enter to reboot..." _
systemctl reboot
