# Guide for AI agents

This file is for coding agents (Claude Code, Codex, OpenCode, …) working on this repository. People should start with [README.md](README.md).

## What this repository is

A NixOS flake (nixos-unstable) that defines:
- one GNOME desktop system per folder in `hosts/`
- a USB installer ISO that installs that system unattended

Everything is declarative: anything that matters about the desktop (apps, design, security, gaming, development tools) is set here, never by hand on the machine.

Target hardware: Intel 12th gen (i5-12600KF) with an NVIDIA RTX 4070. AMD, Intel graphics and VMs are supported through settings.

## Architecture

```
flake.nix
 ├─ nixosConfigurations.<host>   = lib/default.nix mkHost: modules/nixos + hosts/<host>
 ├─ nixosConfigurations.installer = installer/iso.nix
 ├─ packages.iso / packages.docs
 ├─ apps.vm                       = installer/vm.nix (QEMU)
 └─ checks                        = host evaluation, shellcheck, falco-rules, arcmenu, vscodium-extensions

modules/nixos/default.nix   imports every system area + Home Manager, lanzaboote, disko
modules/nixos/options.nix   THE schema: every `dotfiles.*` option (typed, documented)
modules/home/default.nix    Home Manager for the single main user (reads osConfig.dotfiles)
modules/theme.nix           the design, a plain function `pkgs: { ... }` imported where needed
```

**Data flow:** `hosts/<host>/default.nix` sets `dotfiles.*`. Modules read `config.dotfiles.*`, or `osConfig.dotfiles.*` in Home Manager. Modules never test a host name.

## Where things go

| Change | File |
|---|---|
| a new machine setting | declare it in `modules/nixos/options.nix`, read it in the module, set it in `hosts/example/default.nix` if it should be on |
| a native app | `modules/home/apps/packages.nix` (grouped lists) |
| a Flatpak app or a sandbox permission | `modules/home/apps/flatpak.nix` |
| dev tools and VSCodium extensions | `modules/home/apps/development.nix`; system side in `modules/nixos/development/` |
| colours, theme, icons, cursor, fonts, wallpaper | `modules/theme.nix` only |
| GNOME settings | `modules/home/gnome/*.nix` (dconf) |
| a GNOME extension | the list in `modules/home/gnome/extensions/default.nix`, its settings in a file next to it |
| a security layer | `modules/nixos/security/<layer>.nix`, toggled by `dotfiles.security.*` |
| an outbound network exception | `modules/nixos/security/app-firewall.nix` (OpenSnitch rules) |
| inbound ports | the module that needs them (`networking.firewall.extraInputRules`), limited to private ranges |
| the `dots` command | `modules/nixos/tools/dots.sh` (subcommands) and `default.nix` |
| the installer | `installer/install.sh` and `installer/iso.nix` |

## Rules

1. **Every setting is typed.** New `dotfiles.*` options go in `options.nix`, with a type, a default and a description. Features default to on (`enabledByDefault`).
2. **Shell scripts live in their own `.sh` files.** They are wrapped with `pkgs.writeShellApplication` (`runtimeInputs`, `runtimeEnv`) and added to the `shellcheck` check in `flake.nix`. Messages go to stderr when stdout is data.
3. **Security exceptions use exact paths, never names.**
   - OpenSnitch rules match `process.path` against an exact store path (`${pkg}/bin/...`).
   - Falco exceptions require `proc.exepath startswith "${pkg}/"`, since a process name is trivial to fake.
   - Many nixpkgs binaries are wrapped: the program that runs is often `bin/.<name>-wrapped`. Check the package's `postFixup` or `wrapProgram`.
4. **Flatpaks stay sandboxed.** They get no `home` or `host` access; grant specific folders per app, read-only where possible. Don't grant `~/.ssh` (a honeypot key lives there), autostart folders or `xdg-data/flatpak`.
5. **No nix-ld.** Prebuilt Linux binaries don't run by design. Use the nixpkgs build, or Distrobox / Podman for anything else.
6. **One design.** Never hardcode a font, colour or theme name outside `theme.nix`.
7. **Nix files have almost no comments.** Each `.nix` file starts with one short category line (`# Security: hardening`); larger sections may get a short label (`# Privacy`). No explanatory comments in `.nix` files: put explanations in README/docs or commit messages. Shell scripts and other files keep their comments.
8. **Generated files:** CI regenerates and commits `flake.lock` and `docs/options.md`. Don't edit `docs/options.md` by hand.
9. **Commits are authored by the repository owner only.** Do not add `Co-Authored-By` or other AI attribution trailers.
10. **Releases:**
    - Build the ISO only for a release (`v*` tag) or a manual workflow run; a push runs the checks only.
    - Batch changes, then release once.
    - Every release gets an entry in [CHANGELOG.md](CHANGELOG.md).

## Checking your work

There may be no Nix on the machine you run on. CI (`.github/workflows/ci.yml`) is the source of truth:
- **`check` job:** on every push, runs `nix flake check`, which evaluates every host (wrong option names, type errors, failed assertions), shellchecks the scripts, validates the Falco rules, and fetches the ArcMenu and VSCodium extension builds.
- **`iso` job:** on tags or a manual run, builds and publishes the ISO.

To read upstream module or package sources at the pinned revision:

```sh
gh api "repos/NixOS/nixpkgs/contents/<path>?ref=<nixpkgs rev from flake.lock>" -H "Accept: application/vnd.github.raw"
```

## Pitfalls seen in this repo

- `f x { } // y` applies `//` to the result of `f`. Parenthesise.
- `lib.mkIf c ''…'' + "…"` fails with "cannot coerce a set to a string". Parenthesise the string first.
- `systemd.tmpfiles` `v` lines create btrfs subvolumes, used to keep big data out of snapshots and backups.
- OpenSnitch regexps match anywhere unless anchored with `^`.
- Bash 5.2 treats `&` in a `${var//pattern/replacement}` replacement as the match: quote the replacement.
- Home Manager writes into `$HOME` during activation. Use `run`, respect `DRY_RUN`, and never overwrite a file the user owns unless the change merges into it.
