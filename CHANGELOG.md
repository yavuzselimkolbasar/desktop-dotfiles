# Changelog

## v1 (2026-12-13)

The first stable release. Everything below was built and tested as pre-releases (v0.1, v1.0–v1.6), which are now merged into this one.

**What you get**
- **Automatic installer:** disk layout, LUKS2 encryption, btrfs subvolumes, hardware detection, Secure Boot keys (lanzaboote), CachyOS kernel from the binary cache.
- **One design everywhere** (`modules/theme.nix`): dark mode with a blue accent, Marble shell theme, adw-gtk3, Colloid icons, Bibata cursor, Inter and Adwaita Mono. The login screen, GNOME, Qt and Flatpak apps all use it.
- **Security, all on by default:**
  - ClamAV with real-time protection for the whole home folder
  - OpenSnitch app firewall
  - Falco intrusion detection
  - ransomware decoy files and credential honeypots, where the program that touches one is paused
  - AppArmor
  - stricter Flatpak sandboxes
  - hardened nftables firewall
  - encrypted DNS
  - sudo-rs and a locked root account
- **Backups:** hourly btrfs snapshots of /home, and offline encrypted restic backups to a USB drive labelled `DOTS-BACKUP`.
- **Development** (each group is a switch, all on by default): VSCodium, Roblox (Vinegar, Rojo and the Luau tools), AI coding (Claude Code, OpenCode, Codex, Gemini CLI, Ollama), Apple (Swift 6, xtool, iPhone USB tools), and the iOS Simulator (x86Sim) in a locked-down container that Claude Code can drive.
- **Gaming:** Steam with Proton-GE, Game Mode (the Steam Deck interface on its own screen next to the desktop: no logout, no login screen), gamescope, gamemode, MangoHud. Streaming with Sunshine runs only in Game Mode, to home networks or over Tailscale.
- **Browsers:** Brave Origin by default (native, without Rewards, Wallet, VPN or Leo AI), and GNOME Web.
- **The `dots` command:** `doctor`, `security`, `scan`, `snapshots`, `backup`, `switch`, `sync`, `update`, `x86sim`.
- **Updates from GitHub:** `dots sync`, `dots update` and the weekly update take the configuration from this repository. Your machine folder (`hosts/<name>`: username, NextDNS ID, disk, hardware) stays on your computer and is never uploaded.

**New since v1.6**
- Brave Origin replaces the Brave Flatpak: in the dock, in the start menu, and as the default browser for links and web pages.
- A new README, `AGENTS.md` (a guide for AI coding agents: structure, rules, how to check changes) and this changelog.
- Game Mode no longer closes at once when a desktop Steam is still running, and switching modes never shows the login screen.
- Real-time antivirus scans every file in the home folder (caches, games, Flatpak apps, containers and toolchain downloads excepted). `realtimeFolders` is replaced by `realtimeExclude`.
- `dots sync` and `dots update` take the configuration from GitHub, keeping your machine folder; the previous state stays on the branch `before-update`. CI refuses any push that contains a real machine folder.
- Falco: no more false alarms for the keyring, Brave reading its own data, or GDM reading its login settings. Programs are trusted by the exact Nix package they run from.
- x86Sim: its container is rebuilt when its settings change, `dots x86sim` prints the error when the simulator fails to start, `logs` shows its output, and `shell` opens even when it fails.

## Pre-release history

### v1.6: review fixes
- **Security**
  - OpenSnitch: the Steam rule is anchored, and Proton-GE and Sunshine are matched by exact path. The old Sunshine rule never matched. Tailscale is matched by interface, and prompted rules record checksums.
  - Falco: trusted programs must also run from their real package, honeypot exceptions are matched by package path, and AppImages run directly raise an alert.
  - Alerts: only your own programs are paused, along with their children, and alert text is escaped.
  - Termius no longer sees `~/.ssh`. Cartridges reads Steam's folder read-only.
  - x86Sim shares only `~/Developer/x86sim` and has its own network.
- **Apps:** Brave Origin added; Riff (Spotify, Rust) replaces AudioTube; Wine and winetricks removed (Bottles and Proton bring their own); Alpaca and Termius moved into their feature groups.
- **Performance**
  - ClamAV updates every 4 hours.
  - zswap is off, and `nvidia_uvm` loads on demand.
  - LUKS bypasses the kernel workqueues on SSDs.
  - Ollama frees GPU memory after 1 minute.
  - The panel blur is static, and Falco and Flatpak installs run at lower priority.

### v1.5: developer setup, iOS Simulator, Game Mode
- **Development groups:** VSCodium, Roblox, AI coding and Apple.
- **iOS Simulator:** x86Sim in a container, as an MCP server for Claude Code.
- **Game Mode:** the Steam Deck interface as its own session.
- **App changes:** Vesktop, Showtime, Loupe, Papers, Ptyxis and Mission Center; FileZilla is now built by NixOS.
- **Security**
  - nix-ld removed.
  - Steam gets network access in Game Mode without a prompt.
  - Simulator data is kept out of snapshots, backups and virus scans.

### v1.4: one design
- All of the look lives in `modules/theme.nix`. The login screen, GNOME, libadwaita, Qt, Flatpak and Electron apps, the cursor and the lock screen all follow it.

### v1.3: wired network fix
- Ethernet uses the real hardware address again; Hyper-V and some routers rejected the random one. Wi-Fi keeps a private random address per network.

### v1.2: performance tuning (i5-12600KF and RTX 4070)
- **NVIDIA:** VA-API video decoding, a large shader cache that is never trimmed, PAT.
- **System**
  - Split-lock mitigation is off, and NTSYNC is on for Wine and Proton.
  - Rebuilds run at idle priority.
  - Boot no longer waits for the network.
  - Btrfs uses zstd:1 compression.

### v1.1: first VM install fixes
- Flatpak apps install (the firewall now allows `.flatpak-wrapped`).
- The panel layout applies on any monitor.
- ArcMenu works on GNOME 51.

### v1.0: installer and security stack
- **Installer:** the automated installer, and typed `dotfiles.*` settings documented in `docs/options.md`.
- **Security:** ClamAV, OpenSnitch, Falco, ransomware decoys, credential honeypots, AppArmor, Flatpak sandboxing and a hardened firewall.
- **Backups:** snapshots and offline restic backups.
- **Tools:** the `dots` command.

### v0.1: first ISO
- An untested installer ISO, built for one specific machine.
