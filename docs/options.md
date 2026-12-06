# Machine settings (`dotfiles.*`)

Set these in `hosts/<hostname>/default.nix`. Generated from `modules/nixos/options.nix`.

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
"yavuz"
```


