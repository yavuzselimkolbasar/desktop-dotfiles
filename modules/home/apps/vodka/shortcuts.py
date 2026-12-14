"""Add the sandboxed VODKA title to Steam and Cartridges.

vodka-shortcuts EXE NAME: two Steam non-Steam shortcuts, NAME (your saves)
and "NAME Story" (saves of their own), both running EXE in the sandbox, for
every Steam account on this computer. Cartridges (if installed) gets entries
that open those Steam shortcuts.

Run again any time: existing entries are updated in place and keep their
Steam ID, so artwork set for them stays. Steam is only changed while it is
closed (it rewrites shortcuts.vdf when it exits); while it runs, only
Cartridges is updated, for the shortcuts Steam already has.
"""
import binascii
import json
import os
import subprocess
import sys
import time

import vdf


def steam_id(exe, name):
    """The ID Steam gives a non-Steam shortcut (also used by steam://rungameid)."""
    return (binascii.crc32((exe + name).encode()) & 0xFFFFFFFF) | 0x80000000


def as_int32(value):
    """shortcuts.vdf stores the ID as a signed 32-bit number."""
    return value - (1 << 32) if value >= (1 << 31) else value


def main():
    exe, name = sys.argv[1], sys.argv[2]
    steam_running = subprocess.run(["pgrep", "-x", "steam"], capture_output=True).returncode == 0
    if steam_running:
        print("Steam is running: Steam is left as it is (close it and run this again to update it).", file=sys.stderr)

    home = os.path.expanduser("~")
    quoted = f'"{exe}"'
    games = [(name, "--play"), (f"{name} Story", "--play --story")]
    rungame = {}

    userdata = os.path.join(home, ".local/share/Steam/userdata")
    accounts = sorted(os.listdir(userdata)) if os.path.isdir(userdata) else []
    for account in accounts:
        config = os.path.join(userdata, account, "config")
        if not os.path.isdir(config):
            continue
        path = os.path.join(config, "shortcuts.vdf")
        if os.path.exists(path):
            with open(path, "rb") as f:
                data = vdf.binary_load(f)
        else:
            data = {"shortcuts": {}}
        entries = data.setdefault("shortcuts", {})
        for title, options in games:
            entry = next((e for e in entries.values() if e.get("AppName") == title), None)
            if steam_running:
                if entry is not None:
                    rungame[title] = ((entry["appid"] & 0xFFFFFFFF) << 32) | 0x02000000
                continue
            if entry is None:
                entry = {
                    "appid": as_int32(steam_id(quoted, title)),
                    "AppName": title,
                    "icon": "",
                    "ShortcutPath": "",
                    "IsHidden": 0,
                    "AllowDesktopConfig": 1,
                    "AllowOverlay": 1,
                    "OpenVR": 0,
                    "Devkit": 0,
                    "DevkitGameID": "",
                    "DevkitOverrideAppID": 0,
                    "LastPlayTime": 0,
                    "FlatpakAppID": "",
                    "tags": {},
                }
                index = max((int(k) for k in entries), default=-1) + 1
                entries[str(index)] = entry
                print(f"Steam ({account}): added {title}", file=sys.stderr)
            else:
                print(f"Steam ({account}): updated {title}", file=sys.stderr)
            entry["Exe"] = quoted
            entry["StartDir"] = f'"{os.path.dirname(exe)}/"'
            entry["LaunchOptions"] = options
            appid = entry["appid"] & 0xFFFFFFFF
            rungame[title] = (appid << 32) | 0x02000000
        if steam_running:
            continue
        tmp = path + ".tmp"
        with open(tmp, "wb") as f:
            vdf.binary_dump(data, f)
        os.replace(tmp, path)

    if not rungame:
        print("No Steam account found: start Steam once, then run this again.", file=sys.stderr)
        return

    # Cartridges opens the Steam shortcut (it can start programs only when
    # allowed: dotfiles.security.flatpakHostAccess).
    games_dir = os.path.join(home, ".var/app/page.kramo.Cartridges/data/cartridges/games")
    if os.path.isdir(games_dir):
        for title, gameid in rungame.items():
            slug = "vodka_" + ("story" if title.endswith(" Story") else "main")
            path = os.path.join(games_dir, slug + ".json")
            entry = {}
            if os.path.exists(path):
                with open(path) as f:
                    entry = json.load(f)
            entry.update({
                "added": entry.get("added", int(time.time())),
                "blacklisted": False,
                "developer": "VODKA (sandbox)",
                "executable": f"xdg-open steam://rungameid/{gameid}",
                "game_id": slug,
                "hidden": False,
                "last_played": entry.get("last_played", 0),
                "name": title,
                "removed": False,
                "source": "imported",
                "version": 1.5,
            })
            with open(path, "w") as f:
                json.dump(entry, f, indent=4)
            print(f"Cartridges: {title}", file=sys.stderr)


main()
