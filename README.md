<div align="center">

# desktop-dotfiles

**A secure, fast GNOME desktop on NixOS, installed from one USB stick.**

Gaming, development and privacy out of the box, with every setting in one declarative config.

[Download v1](https://github.com/yavuzselimkolbasar/desktop-dotfiles/releases/latest) · [Install](#install) · [What's inside](#whats-inside) · [Settings reference](docs/options.md) · [Changelog](CHANGELOG.md)

![The desktop](images/Screenshot.png)

</div>

---

## At a glance

| | |
|---|---|
| 🖥️ **Desktop** | GNOME on Wayland with one consistent dark design: shell, apps, Flatpaks, Qt apps, the login screen |
| 🛡️ **Security** | App firewall, antivirus, intrusion detection, ransomware traps, credential honeypots, Secure Boot, full-disk encryption. All on by default |
| 🎮 **Gaming** | Steam with Proton-GE, a **Game Mode** session (the Steam Deck interface), streaming to your devices |
| 🧑‍💻 **Development** | VSCodium, AI coding tools, Roblox, Swift, and the iOS Simulator in a sandbox |
| 💾 **Backups** | Hourly snapshots and encrypted offline backups to a USB drive |
| ⚡ **Performance** | CachyOS kernel, a P/E-core aware scheduler, tuned for an Intel 12th gen + NVIDIA RTX desktop |

---

## Install

1. **Download** the ISO from the [latest release](https://github.com/yavuzselimkolbasar/desktop-dotfiles/releases/latest) and check it against `SHA256SUMS`.
2. **Write it** to a USB stick with [Rufus](https://rufus.ie) (choose **DD image**) or [Fedora Media Writer](https://fedoraproject.org/workstation/download).
3. **Boot it** in UEFI mode with Secure Boot **off**. The installer asks for:
   - the disk (**it is wiped completely**)
   - your name, password and computer name
   - timezone, keyboard and language
   - a disk encryption passphrase
   - optionally, a NextDNS profile

   It detects your CPU, GPU and an existing Windows install by itself. Nothing is written until you type `yes`.
4. **After the first boot**, run `dots doctor`. Then:
   - **Secure Boot:** clear the keys in your firmware ("Setup Mode"), boot twice, then turn Secure Boot on.
   - **Optional TPM unlock**, which skips the passphrase at boot (only safe with Secure Boot on):
     `sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/disk/by-partlabel/disk-main-root`
   - Flatpak apps install in the background after your first login.

> [!WARNING]
> The installer erases the **whole disk** it installs to. To dual boot, keep Windows on a different disk.

---

## Everyday use: the `dots` command

| Command | Does |
|---|---|
| `dots switch` | apply the configuration now (`dots boot`: on the next reboot) |
| `dots sync` | take the latest configuration from GitHub and apply it (download only: your machine folder never leaves the computer) |
| `dots update` | take the latest configuration from GitHub, update everything (system, kernel, apps) and apply it |
| `dots edit` | edit this machine's settings, then apply them |
| `dots doctor` | health and security report |
| `dots security` | the state of every security layer, recent alerts, quarantine |
| `dots scan [folder]` | scan for malware |
| `dots snapshots` | list the hourly snapshots of your home folder |
| `dots backup …` | `prepare /dev/sdX`, `now`, `status`, `password`, `open` / `close` |
| `dots x86sim` | start the iOS Simulator (`dots x86sim help` for more) |
| `dots windows` | reboot into Windows once (also <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>W</kbd>) |
| `dots clean` | delete old system versions |

Your configuration lives in `/etc/nixos`, a git repository. Updates take the latest configuration from GitHub (`dotfiles.source`), always keeping your own `hosts/<name>` folder; the previous state stays on the branch `before-update`. They run by themselves every week and apply at the next reboot; your computer never restarts on its own.

### Common changes

| I want to… | Edit |
|---|---|
| change a machine setting (DNS, kernel, keyboard…) | `hosts/<hostname>/default.nix` ([all settings](docs/options.md)) |
| add or remove an app | `modules/home/apps/packages.nix` (native) or `flatpak.nix` (sandboxed) |
| change the look | `modules/theme.nix` |
| add a GNOME extension | `modules/home/gnome/extensions/default.nix` |
| add a keyboard shortcut | `modules/home/gnome/keybindings.nix` |
| turn gaming, development or streaming off | `dotfiles.features.*` in the host file |
| turn a security layer or backups off | `dotfiles.security.*` / `dotfiles.backup.*` in the host file |

---

## What's inside

### 🛡️ Security

Every layer is a switch under `dotfiles.security` and is on by default. All findings go to the same three places: a desktop notification, `journalctl -t dots-alert`, and `dots security`.

| Layer | What it does |
|---|---|
| **Inbound firewall** (nftables) | Drops everything unsolicited. GSConnect answers only the local network; game streaming only private networks and Tailscale. |
| **App firewall** (OpenSnitch) | Asks the first time a program connects anywhere; denies it if you don't answer. Rules are tied to the program's exact path and checksum. |
| **Antivirus** (ClamAV) | Scans every file in your home folder when it is opened (caches and installed games excepted), plus a weekly full scan. Infected files are blocked and quarantined. |
| **Intrusion detection** (Falco) | Watches for info-stealers, persistence and dropped payloads. Trusted programs are recognised by their real package, not just their name. |
| **Ransomware traps** | Hidden decoy files. A program that changes one is **paused at once**, along with the programs it started. |
| **Credential honeypots** | Fake cloud keys, SSH keys, wallets and git tokens. A program that opens one is **paused at once**. |
| **Sandboxing** | Desktop apps are Flatpaks without access to your home folder; adjust in Flatseal. VSCodium, FileZilla and Brave Origin are native. |
| **Hardening** | Secure Boot, LUKS2, sudo-rs, a locked root account, AppArmor, hardened kernel settings, encrypted DNS, MAC randomisation |

### 🎮 Gaming

- **Steam** with Proton-GE, gamescope, gamemode and MangoHud (<kbd>F12</kbd>).
- **Game Mode:** the Steam Deck interface on its own screen next to the desktop. Click the gamepad button at the bottom of the start menu; Steam's *Switch to Desktop* brings you back. No logout, no login screen.
- **Streaming** (Game Mode only): Sunshine streams to Moonlight or Artemis at home, or from anywhere over Tailscale (`sudo tailscale up --accept-dns=false` once).
  First time, on the desktop:
  1. Run `systemctl --user start sunshine`.
  2. Open https://localhost:47990, create a login and pair your devices.
  3. Stop it again with `systemctl --user stop sunshine`.
- Also included: Bottles, Prism Launcher, Sober, Cartridges, ProtonUp-Qt.

### 🧑‍💻 Development

Each group is a switch under `dotfiles.features`, all on by default.

| Group | What you get |
|---|---|
| `development` | **VSCodium** (VS Code without telemetry) with Nix, GitLens, YAML, TOML, direnv; `gh`, lazygit, ripgrep, fd, jq; Podman and **Distrobox** for other distros' toolchains |
| `roblox` | **Roblox Studio** (Vinegar), **Rojo**, Wally, Luau, luau-lsp, StyLua, Selene, Lune, darklua |
| `ai` | **Claude Code**, OpenCode, Codex, Gemini CLI; Claude Code and Continue extensions; **Ollama** on the GPU with **Alpaca** to chat |
| `apple` | **Swift 6**, SourceKit-LSP, **xtool** (build and install iPhone apps without a Mac), iPhone USB tools |

**iOS Simulator:** `dots x86sim` runs [x86Sim](https://github.com/x86sim/x86sim), Apple's simulator on Linux.
- It runs in a locked-down container that sees only its own data and `~/Developer/x86sim`.
- It has its own network.
- Claude Code can drive it as the `x86sim` MCP server.
- Apple's licence allows its simulators only on Apple computers.

### 🖥️ Desktop and apps

- **Design:** dark mode with a blue accent, the Marble shell theme, adw-gtk3, Colloid icons, the Bibata cursor, and the Inter and Adwaita Mono fonts. All of it is defined in [`modules/theme.nix`](modules/theme.nix).
- **Extensions:** dash-to-panel, ArcMenu, Blur my Shell, Tiling Shell, GSConnect, Caffeine, AppIndicator, Just Perfection, Clipboard Indicator and more.
- **Apps:**
  - Brave Origin (default browser)
  - Vesktop (Discord) and qBittorrent
  - Bitwarden and Ente Auth
  - Spotify (the spotifast client) and Showtime
  - Mission Center, Bazaar (app store), OBS, Easy Effects

### ⚡ Performance

- **Kernel:** CachyOS (an x86-64-v3 build when supported), with the LAVD scheduler (aware of P- and E-cores).
- **Gaming and system:** ntsync for Wine and Proton, split-lock slowdown off, zram, BBR networking.
- **NVIDIA:** open modules, GPU video decoding, and a 12 GB shader cache that persists between sessions.
- **Background work stays out of the way:** rebuilds, scans and app installs run at idle priority.

### 💾 Backups

- **Snapshots:** your home folder every hour (kept: 12 hourly, 7 daily, 4 weekly, 6 monthly), and the system daily. Ransomware running as you can't change them. Restore a file from `/home/.snapshots/<n>/snapshot/`.
- **Offline backups** (restic, encrypted):
  1. Run `dots backup prepare /dev/sdX` once on a USB drive.
  2. From then on, plugging the drive in backs up your files and checks the backup.
  3. Save the password from `dots backup password` in your password manager.

---

## How it's organised

Three layers, each one using only the one below it:

```
hosts/<machine>/default.nix     WHAT this machine is      a short list of settings
          │
modules/nixos/options.nix       THE SETTINGS              every setting, typed and documented
          │
modules/nixos/ + modules/home/  HOW it's built            one folder per area; reads settings,
                                                          never a machine name
```

```
flake.nix               entry point: machines, ISO, VM, checks, docs
lib/default.nix         finds machines in hosts/, renders docs
hosts/example/          a machine: settings + generated hardware file
modules/theme.nix       the whole design in one place
modules/nixos/          system: system/ hardware/ desktop/ network/ security/
                        backup/ performance/ gaming/ development/ maintenance/
                        tools/ (the dots command)
modules/home/           your user: apps/ (packages, flatpaks, dev tools) and gnome/
installer/              the USB installer (iso.nix, install.sh) and a test VM
docs/options.md         every setting, generated from options.nix
```

A typo in a setting (for example `gpu = "nvdia"`) fails at once with a clear message, because every setting has a type.

**Using it on an existing NixOS install:**
1. Copy `hosts/example/` to `hosts/<hostname>/`, leaving out `dotfiles.disk.device`.
2. Generate its hardware file: `sudo nixos-generate-config --show-hardware-config > hosts/<hostname>/hardware.nix`
3. Apply it: `sudo nixos-rebuild switch --flake .#<hostname>`

| Command | Does |
|---|---|
| `nix flake check` | evaluates every machine and lints the scripts |
| `nix build .#iso` | builds the installer ISO |
| `nix run .#vm` | tries the installer in a QEMU VM |
| `nix build .#docs` | renders `docs/options.md` |
| `nix develop` / `nix fmt` | dev shell / format the Nix files |

CI runs the checks on every push and builds the ISO only for release tags (`v*`).

Working on this repo with an AI agent? See [AGENTS.md](AGENTS.md).
