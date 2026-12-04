# nixos-dotfiles

My NixOS configuration: GNOME on nixos-unstable with flakes, tuned for gaming, security and privacy. It comes with a bootable ISO that installs everything automatically.

![screenshot](images/Screenshot.png)

---

## Stack

| | |
|---|---|
| **OS** | NixOS unstable, flakes |
| **Desktop** | GNOME (Wayland) + GDM |
| **Kernel** | CachyOS (from binary cache, x86-64-v3 build when the CPU supports it) |
| **Scheduler** | scx_lavd through scx_loader |
| **Disk** | disko: GPT, LUKS2 full-disk encryption, btrfs subvolumes with zstd |
| **Boot** | lanzaboote Secure Boot, keys created and enrolled automatically |
| **DNS** | DNS-over-TLS through systemd-resolved (NextDNS or Quad9) |
| **Packages** | Nix, Home Manager, Flatpak (Flathub) |

---

## Install with the ISO

### 1. Get the ISO

**Without Linux (Windows is fine):** GitHub builds it for you.

1. Push this repo to GitHub (Actions must be enabled).
2. Open the **Actions** tab, then the **Build installer ISO** run, and download the `nixos-installer-iso` artifact (a zip with the `.iso` inside).
3. Optional: push a tag such as `v1` and the ISO is attached to a **Release** instead.

You can also start a build by hand from **Actions → Build installer ISO → Run workflow**.

**On Linux with Nix:**

```bash
nix build .#iso
# result/iso/*.iso
```

### 2. Write it to a USB stick

Use [Rufus](https://rufus.ie) (pick **DD image mode** when it asks) or [Fedora Media Writer](https://fedoraproject.org/workstation/download). On Linux: `sudo dd if=result/iso/*.iso of=/dev/sdX bs=4M status=progress`.

### 3. Boot it

Boot the stick in **UEFI** mode (Secure Boot must be **off** for the installer). The installer starts on its own and asks for:

- the disk (it is **wiped completely**)
- username, password, computer name
- timezone, keyboard layout, language
- a disk encryption passphrase (recommended)
- optional NextDNS profile ID

CPU, GPU (including whether NVIDIA can use the open kernel modules), CPU feature level and an existing Windows install are detected automatically. You get one summary screen and must type `yes` before anything is written.

If you aren't on a wired network, it opens `nmtui` to connect to Wi-Fi first.

### 4. After the first boot

- **Secure Boot:** in your firmware settings, reset or clear the Secure Boot keys ("Setup Mode"), boot NixOS twice, then turn Secure Boot on. Check with `sbctl status`.
- **Optional TPM unlock** (no passphrase at boot, only safe with Secure Boot on):
  `sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/disk/by-partlabel/disk-main-root`
- Flatpak apps install in the background after the first login. This can take a few minutes.

> **Dual boot:** the installer erases the whole disk it installs to. Put Windows on a **different** disk; the `winboot` command and the Ctrl+Alt+W shortcut reboot into it.

---

## Structure

```
.
├── flake.nix                 # hosts are found automatically in ./hosts
├── lib/host-defaults.nix     # every per-machine setting with its default
├── hosts/
│   └── <hostname>/
│       ├── vars.nix          # this machine's settings (written by the installer)
│       ├── default.nix       # machine-specific extras
│       └── hardware-configuration.nix
├── modules/
│   ├── core.nix              # users, locale, nix, nh
│   ├── boot.nix              # lanzaboote / systemd-boot, plymouth, initrd
│   ├── disko.nix             # partition layout + LUKS + btrfs
│   ├── kernel.nix            # CachyOS kernel + binary cache
│   ├── hardware.nix          # CPU/GPU, firmware, zram, trim, scrub, peripherals
│   ├── audio.nix             # PipeWire + device rules
│   ├── desktop.nix           # GNOME, Flatpak, fonts, winboot
│   ├── gaming.nix            # Steam, Proton-GE, gamescope, gamemode
│   ├── network.nix           # NetworkManager, firewall, encrypted DNS
│   ├── security.nix          # sudo-rs, kernel/sysctl hardening
│   ├── performance.nix       # sched_ext, network/memory tuning
│   ├── maintenance.nix       # weekly auto-upgrade
│   └── home.nix              # Home Manager wiring
├── home/                     # GNOME settings, user packages, Flatpaks, MangoHud
└── installer/
    ├── iso.nix               # the installer ISO
    └── install.sh            # the install script
```

## Day to day

```bash
sudo nixos-rebuild switch --flake /etc/nixos   # or: nh os switch
sudo nix flake update --flake /etc/nixos       # update everything
```

Edit `/etc/nixos/hosts/<hostname>/vars.nix` to change machine settings (DNS, kernel, keyboard, ...).

## Using this on an already-installed machine

Create `hosts/<hostname>/` like `hosts/example/`, set `useDisko = false;` in `vars.nix`, and generate a hardware config that includes your filesystems:

```bash
sudo nixos-generate-config --show-hardware-config > hosts/<hostname>/hardware-configuration.nix
git add hosts/<hostname>
sudo nixos-rebuild switch --flake .#<hostname>
```

---

## Notable features

- **Automatic installer ISO**: disk layout, encryption, hardware detection, Secure Boot keys
- **CachyOS kernel from cache**: no local kernel compile
- **Full-disk encryption** (LUKS2) with btrfs `@`, `@home`, `@nix`, `@log`
- **Secure Boot** via lanzaboote with automatic key enrollment (Microsoft keys kept)
- **Encrypted DNS** for every lookup, DHCP DNS ignored
- **Hardening**: sudo-rs (wheel only), dbus-broker, locked root account, kernel image protection, boot editor disabled, hardened sysctls, firewall
- **Weekly auto-upgrade** that applies on the next reboot (never reboots on its own); `nh` cleans old generations
- **zram** swap with matching VM tuning, BBR + FQ, sched_ext LAVD
- **MangoHud** pre-configured, toggled with F12
- `winboot`: reboot into Windows once

## GNOME extensions

dash-to-panel · arc-menu · blur-my-shell · tiling-shell · user-themes · gsconnect · caffeine · appindicator · just-perfection · quick-settings-audio-panel · clipboard-indicator
