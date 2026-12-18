# Machine settings (`dotfiles.*`)

Set these in `hosts/<hostname>/default.nix`. Generated from `modules/nixos/options.nix`.

## dotfiles\.backup\.drive\.folder

Folder on that drive holding the restic repository\.



*Type:*
string matching the pattern \[A-Za-z0-9\._-]+



*Default:*

```nix
"DotsBackup"
```



## dotfiles\.backup\.drive\.uuid



UUID of a second internal drive (` lsblk -o NAME,UUID,LABEL `) for a
daily encrypted restic backup of the same folders as the offline
backup, with the same password\. The drive stays connected, so
ransomware could reach it: keep the offline backup as well\. null: off\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"0123456789ABCDEF"
```



## dotfiles\.backup\.offline\.enable



Whether to enable encrypted offline backups with restic\. Plug in a drive labelled
` DOTS-BACKUP ` (` dots backup prepare `) and the backup runs by itself;
the drive is not mounted at any other time
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.backup\.offline\.extraPaths



Paths to back up in addition to /home, /etc/nixos and the Secure Boot keys\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



*Example:*

```nix
[
  "/mnt/games/saves"
]
```



## dotfiles\.backup\.snapshots



Btrfs snapshots with snapper: ` /home ` every hour, ` / ` every day\.
Snapshots are read-only, so ransomware running as your user cannot
change them\. Browse them in ` /home/.snapshots `\.



*Type:*
boolean



*Default:*

```nix
config.dotfiles.disk.device != null
```



## dotfiles\.boot\.secureBoot



Whether to enable Secure Boot with lanzaboote (keys are generated and enrolled automatically)\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.boot\.windows



Whether to enable Windows dual-boot helpers (` dots windows `, Ctrl+Alt+W)\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```



## dotfiles\.desktop\.monitors



A monitors\.xml (what Settings → Displays saves in
~/\.config/monitors\.xml) for the login screen, so it uses the same
primary monitor and layout as the desktop\. Copy the file into the
host folder after changing the displays\. null: the login screen
picks a monitor itself\.



*Type:*
null or absolute path



*Default:*

```nix
null
```



*Example:*

```nix
./monitors.xml
```



## dotfiles\.desktop\.windowPlacement



Where app windows open, by window class (StartupWMClass in the app’s
\.desktop file; on Wayland the app id)\. Every new main window of the
app is moved there; dialogs and popups are left alone\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  brave-origin = { connector = "DP-1"; width = 0.5; };
  vesktop = { connector = "DP-1"; x = 0.5; width = 0.5; };
}

```



## dotfiles\.desktop\.windowPlacement\.\<name>\.connector



Monitor connector, as in monitors\.xml\.



*Type:*
string



*Example:*

```nix
"DP-1"
```



## dotfiles\.desktop\.windowPlacement\.\<name>\.height



Height, as a fraction of the monitor’s usable height\.



*Type:*
integer or floating point number between 0 and 1 (both inclusive)



*Default:*

```nix
1
```



## dotfiles\.desktop\.windowPlacement\.\<name>\.width



Width, as a fraction of the monitor’s usable width\.



*Type:*
integer or floating point number between 0 and 1 (both inclusive)



*Default:*

```nix
1
```



## dotfiles\.desktop\.windowPlacement\.\<name>\.x



Left edge, as a fraction of the monitor’s usable width\.



*Type:*
integer or floating point number between 0 and 1 (both inclusive)



*Default:*

```nix
0
```



## dotfiles\.desktop\.windowPlacement\.\<name>\.y



Top edge, as a fraction of the monitor’s usable height\.



*Type:*
integer or floating point number between 0 and 1 (both inclusive)



*Default:*

```nix
0
```



## dotfiles\.disk\.device



Disk that disko partitions (ESP + LUKS2 + btrfs subvolumes)\.
null means the disk is not managed here: then hardware\.nix must
define ` fileSystems ` itself (machines installed by hand)\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_XXXX"
```



## dotfiles\.disk\.encrypt



Whether to enable LUKS2 full-disk encryption\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.disk\.extraMounts



Extra filesystems\. ` nofail ` and ` x-gvfs-show ` are added automatically\.



*Type:*
attribute set of (attribute set)



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  "/mnt/games" = {
    device = "/dev/disk/by-uuid/XXXX";
    fsType = "ntfs3";
    options = [
      "uid=1000"
      "gid=100"
    ];
  };
}
```



## dotfiles\.disk\.tpmUnlock



Whether to enable unlocking the encrypted disk with the TPM at boot, without typing the
passphrase\. It needs Secure Boot and a TPM key added once with
` sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/disk/by-partlabel/disk-main-root `;
until then, and whenever the TPM refuses (Secure Boot turned off or its
keys changed), the passphrase prompt appears as before
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.ai



Whether to enable AI coding: Claude Code, OpenCode, Codex and Gemini CLIs, the Claude Code
and Continue editor extensions, and Ollama for local models on the GPU
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.apple



Whether to enable Apple development: Swift 6 with SourceKit-LSP, xtool to build, sign and
install iOS apps from Linux, and iPhone/iPad USB tools (needs ` development `)
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.autoUpgrade



Whether to enable the weekly automatic update (applied on the next reboot)\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.development



Whether to enable developer tools: VSCodium with extensions, Git and GitHub CLI, direnv,
Nix language tools, Podman and Distrobox for other distros’ toolchains
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.gaming



Whether to enable Steam, Proton-GE, gamescope and gamemode\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.hardening



Whether to enable kernel and network hardening\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.roblox



Whether to enable Roblox development: Studio (through Vinegar), Rojo, Wally, Luau LSP,
StyLua, Selene, Lune and darklua; ` roblox-check ` for types, lint and
formatting, and Studio’s MCP server for AI tools (` roblox-studio-mcp `,
with ` ai `) (needs ` development `)
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.features\.streaming



Whether to enable game streaming to Moonlight or Artemis with Sunshine (the host Apollo is
built on), running only while in Game Mode and reachable only from local
and private networks (needs gaming)
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.hardware\.cpu



CPU vendor: selects microcode and KVM module\.



*Type:*
one of “intel”, “amd”



## dotfiles\.hardware\.gpu



Main GPU vendor: selects the graphics driver\.



*Type:*
one of “intel”, “amd”, “nvidia”



## dotfiles\.hardware\.nvidiaOpen



Use NVIDIA’s open kernel modules\. Needs an RTX 20 / GTX 16 series card or newer\.



*Type:*
boolean



*Default:*

```nix
true
```



## dotfiles\.kernel



Kernel to boot\. Any CachyOS variant from nix-cachyos-kernel
(` cachyos-latest `, ` cachyos-latest-x86_64-v3 `, ` cachyos-lts `, …),
or ` latest ` / ` default ` for the stock NixOS kernels\.



*Type:*
string



*Default:*

```nix
"cachyos-latest"
```



*Example:*

```nix
"cachyos-latest-x86_64-v3"
```



## dotfiles\.locale\.keyboard\.layout



XKB keyboard layout, used on the console, in GDM and in GNOME\.



*Type:*
string



*Default:*

```nix
"us"
```



*Example:*

```nix
"tr"
```



## dotfiles\.locale\.keyboard\.variant



XKB keyboard variant\. Empty for the default variant\.



*Type:*
string



*Default:*

```nix
""
```



*Example:*

```nix
"intl"
```



## dotfiles\.locale\.language



System locale\.



*Type:*
string



*Default:*

```nix
"en_US.UTF-8"
```



## dotfiles\.locale\.timezone



IANA timezone\.



*Type:*
string



*Default:*

```nix
"UTC"
```



*Example:*

```nix
"Europe/Istanbul"
```



## dotfiles\.network\.mullvad



Whether to enable Mullvad VPN: the daemon, the desktop app and a switch in GNOME’s quick
settings\. Off until you log in with your account number in the app
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.network\.nextdnsProfile



NextDNS profile ID for encrypted DNS\. null uses Quad9\.



*Type:*
null or string matching the pattern \[a-zA-Z0-9]+



*Default:*

```nix
null
```



*Example:*

```nix
"abc123"
```



## dotfiles\.network\.tailscale



Whether to enable Tailscale, a private network between your devices (game streaming from
anywhere, SSH)\. Inactive until ` sudo tailscale up --accept-dns=false `;
no logs are sent to Tailscale
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.network\.tailscaleGameModeOnly



Connect Tailscale only while Steam’s Game Mode runs (for streaming from
outside the home), and disconnect it again back on the desktop\. Needs
` network.tailscale ` and ` features.gaming `; log in once with
` sudo tailscale up --accept-dns=false `\.



*Type:*
boolean



*Default:*

```nix
false
```



## dotfiles\.security\.antivirus\.enable



Whether to enable ClamAV with signature updates every 4 hours and a weekly full scan (uses about 1\.5 GB of RAM)\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.antivirus\.realtime



Whether to enable real-time protection: every file in your home folder is scanned when
opened, and infected ones are blocked and moved to quarantine
(caches, installed games, Flatpak apps and containers excepted)
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.antivirus\.realtimeExclude



More folders in your home folder, relative to it, that real-time protection skips (e\.g\. huge build folders that would slow down)\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



*Example:*

```nix
[
  "Developer/big-project/node_modules"
]
```



## dotfiles\.security\.appFirewall



Whether to enable OpenSnitch: asks before any program connects to the internet for the
first time\. System services are allowed; your answers are remembered
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.apparmor



Whether to enable the AppArmor security module and its profiles\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.flatpakHostAccess



Flatpak apps (by ID) that may run commands outside their sandbox
(` flatpak-spawn --host `), which game launchers such as Cartridges need
to start games\. Such an app, or anything that takes it over, can then
do anything you can: grant it only to apps you trust\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



*Example:*

```nix
[
  "page.kramo.Cartridges"
]
```



## dotfiles\.security\.honeypots



Whether to enable credential honeypots: fake cloud keys, SSH key, crypto wallet and git
token where info-stealers look first\. A program that opens one is
paused at once and you are alerted
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.intrusionDetection



Whether to enable Falco: watches system calls for suspicious behaviour (eBPF)\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.ransomwareTraps



Whether to enable hidden decoy files in the home folders\. A program that modifies,
renames or deletes one is paused at once and you are alerted
\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.security\.sandboxFlatpaks



Whether to enable stricter Flatpak sandboxes: no app gets the whole home folder unless granted\.



*Type:*
boolean



*Default:*

```nix
true
```



*Example:*

```nix
true
```



## dotfiles\.source\.branch



Branch of the repository to follow\.



*Type:*
string



*Default:*

```nix
"main"
```



## dotfiles\.source\.repository



Git repository that ` dots update ` and the weekly update take the
configuration from\. This machine’s own folder (hosts/\<name>) is always
kept\. null: only update the flake inputs, never the configuration\.



*Type:*
null or string



*Default:*

```nix
"https://github.com/yavuzselimkolbasar/desktop-dotfiles"
```



## dotfiles\.user\.fullName



Display name of the main user\.



*Type:*
string



*Default:*

```nix
""
```



## dotfiles\.user\.name



Login name of the main user (admin, member of wheel)\.



*Type:*
string matching the pattern \[a-z_]\[a-z0-9_-]{0,31}



*Example:*

```nix
"alex"
```



## dotfiles\.vodka\.dataDir



Folder in your home for the sandbox’s private home (Proton prefix,
saves, caches) and optional runtimes (DLSS, FSR, XeSS, SDL3…)\.



*Type:*
string



*Default:*

```nix
"Games/vodka-sandbox"
```



## dotfiles\.vodka\.gameDir



Folder holding the title’s game_scarlett_master\.exe\. Setting it turns
on the ` vodka-sandbox ` command (needs ` features.gaming `)\. VODKA and
Microsoft’s shader compiler are downloaded at a pinned version and
checksum: enabling this accepts the Microsoft Windows SDK license\.
null: off\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/run/media/alex/Games/My Game/game"
```



## dotfiles\.vodka\.mods



The reviewed mods (modules/home/apps/vodka/mods\.nix): VISE with its
scripts and plugins, native mods, Menyoo and the Discord Rich
Presence helper, pinned by checksum\. The game folder gets a writable
layer in ` dataDir `/runner for their settings and logs\.



*Type:*
boolean



*Default:*

```nix
false
```



## dotfiles\.vodka\.name



Title in Steam and Cartridges (` vodka-sandbox --shortcuts `): one entry
with your saves and one, “\<name> Story”, with saves of its own\.



*Type:*
string matching the pattern \[^"
]+



*Default:*

```nix
"VODKA"
```



*Example:*

```nix
"My Game"
```



## dotfiles\.vodka\.network



Internet for the sandbox\. “none”: no network\. “mullvad”: a Mullvad
WireGuard tunnel of the game’s own, whether or not the system’s
Mullvad is on; nothing else is affected, and the game can’t reach
the internet around it\. Set it up once with ` vodka-vpn-setup `\.
Needs ` network.mullvad ` and ` security.appFirewall `\.



*Type:*
one of “none”, “mullvad”



*Default:*

```nix
"none"
```



## dotfiles\.vodka\.settings



Environment for the game (VODKA’s LARP_\* settings, VODKA_CONSOLE,
VODKA_GAME_ARGS)\. In-game picture settings stay in each save folder\.



*Type:*
attribute set of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  LARP_RESOLUTION = "2560x1440";
  LARP_RT = "hardware";
  VODKA_GAME_ARGS = "-skipToIIS";
}
```


