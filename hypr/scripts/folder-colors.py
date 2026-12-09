#!/usr/bin/env python3
"""Papirus folder icons in Caelestia's accent colour (Hyprland). No root, no theme rename.

Icon lookup merges every base dir that has a theme of the same name, user dir first. So the recoloured folder icons go
to ~/.local/share/icons/<Papirus|Papirus-Dark>/<size>/places/ with a copy of the theme's index.theme, and everything
else still comes from /usr/share/icons. Source: Papirus' default blue folders (every places/ symlink that points at a
folder-blue* file), with its three blues swapped for shades of `primary` from ~/.local/state/caelestia/scheme.json.
Run by app-theme.sh (Hyprland start + every Caelestia colour change). `--remove` deletes the overrides (stock blue).
Shared with niri: iNiR also uses Papirus-Dark, so folders there keep the last Caelestia accent.
"""
import json
import os
import re
import shutil
import sys

SYS = "/usr/share/icons"
USER = os.path.expanduser("~/.local/share/icons")
THEMES = ("Papirus", "Papirus-Dark")
SCHEME = os.path.expanduser("~/.local/state/caelestia/scheme.json")
STAMP = ".caelestia-folders"   # marks dirs we own, so --remove / rebuilds never touch anything else
VERSION = "1"                  # bump when the output changes, so existing overrides get rebuilt


def mix(hex_, other, t):
    a = [int(hex_[i:i + 2], 16) for i in (0, 2, 4)]
    b = [int(other[i:i + 2], 16) for i in (0, 2, 4)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


def owned(path):
    return os.path.exists(os.path.join(path, STAMP))


def remove():
    for t in THEMES:
        d = os.path.join(USER, t)
        if owned(d):
            shutil.rmtree(d)


def main():
    if "--remove" in sys.argv:
        remove()
        return 0
    with open(SCHEME) as f:
        primary = json.load(f)["colours"]["primary"].lstrip("#").lower()
    if not re.fullmatch(r"[0-9a-f]{6}", primary):
        return 1
    # Papirus blue → accent: folder front, folder back (darker), glyph on the folder (much darker); 16px uses #4285f4
    swap = {
        "5294e2": "#" + primary,
        "4285f4": "#" + primary,
        "4877b1": mix(primary, "000000", 0.22),
        "1d344f": mix(primary, "000000", 0.70),
    }
    pat = re.compile("#(" + "|".join(swap) + ")", re.I)
    stamp = f"{primary} v{VERSION}\n"
    rebuilt = False

    for theme in THEMES:
        src_root, dst_root = os.path.join(SYS, theme), os.path.join(USER, theme)
        if not os.path.isfile(os.path.join(src_root, "index.theme")):
            continue
        if os.path.exists(dst_root) and not owned(dst_root):
            print(f"folder-colors: {dst_root} exists and isn't ours, skipping", file=sys.stderr)
            continue
        try:   # same colour already built: nothing to do (runs at every login and colour change)
            if open(os.path.join(dst_root, STAMP)).read() == stamp:
                continue
        except OSError:
            pass
        rebuilt = True
        tmp = dst_root + ".new"
        shutil.rmtree(tmp, ignore_errors=True)
        os.makedirs(tmp)
        shutil.copy(os.path.join(src_root, "index.theme"), tmp)
        open(os.path.join(tmp, STAMP), "w").write(stamp)
        for size in sorted(os.listdir(src_root)):
            places = os.path.join(src_root, size, "places")
            if not os.path.isdir(places):
                continue
            out = os.path.join(tmp, size, "places")
            done = {}
            for name in os.listdir(places):
                p = os.path.join(places, name)
                target = os.path.basename(os.path.realpath(p))
                if not re.match(r"[a-z]+-blue[-.]", target) or not target.endswith(".svg"):   # folder-blue-*, user-blue-home, …
                    continue
                if target not in done:   # recolour each real file once, name aliases become symlinks to it
                    os.makedirs(out, exist_ok=True)
                    with open(os.path.realpath(p)) as f:
                        svg = pat.sub(lambda m: swap[m.group(1).lower()], f.read())
                    with open(os.path.join(out, target), "w") as f:
                        f.write(svg)
                    done[target] = True
                if name != target:
                    os.symlink(target, os.path.join(out, name))
        # swap without a gap: old aside, new in, then delete the old one (apps never see the dir missing)
        old = dst_root + ".old"
        shutil.rmtree(old, ignore_errors=True)
        if os.path.exists(dst_root):
            os.rename(dst_root, old)
        os.rename(tmp, dst_root)
        shutil.rmtree(old, ignore_errors=True)
    if not rebuilt:
        return 0
    # KDE apps (Dolphin) keep rendered icons in this cache; drop it so they pick up the new colour on restart
    try:
        os.unlink(os.path.expanduser("~/.cache/icon-cache.kcache"))
    except FileNotFoundError:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
