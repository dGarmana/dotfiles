#!/bin/sh
# limine-lucid/apply.sh [--dry-run] [--no-wallpaper]
# Themes the Limine boot menu from the current Lucid palette and wallpaper:
#  - copies the wallpaper to the ESP as a screen-sized JPEG (a few hundred KB,
#    not the multi-MB original, so the menu does not wait on it)
#  - sets Limine's global colour options at the top of /boot/limine.conf,
#    inside a marked block that this script replaces on every run
# The boot entries below the block are left alone. The first run keeps the
# original as /boot/limine.conf.pre-lucid. Run it again after a theme change.
# --dry-run prints the new header and changes nothing.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
conf=/boot/limine.conf
wall_name=lucid-wallpaper.jpg
dry=no
use_wall=yes
for a in "$@"; do
    case "$a" in
        --dry-run) dry=yes ;;
        --no-wallpaper) use_wall=no ;;
        *) echo "unknown option: $a" >&2; exit 2 ;;
    esac
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# the theme block, from your palette (run as you, so it reads your cache)
python3 "$here/theme.py" "$use_wall" "$wall_name" > "$tmp/block"

if [ "$use_wall" = yes ]; then
    wall=$(python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/.cache/lucid/colours.json")))["image"])')
    size=$(hyprctl monitors -j 2>/dev/null | python3 -c 'import json,sys;m=json.load(sys.stdin)[0];print(f"{m[\"width\"]}x{m[\"height\"]}")' 2>/dev/null || echo 1920x1200)
    magick "$wall[0]" -resize "$size^" -gravity center -extent "$size" -strip \
        -quality 90 -sampling-factor 4:2:0 "$tmp/$wall_name"
    echo "wallpaper: $(basename "$wall") -> $size JPEG, $(du -k "$tmp/$wall_name" | cut -f1) KB"
fi

sudo -v
# swap the block into the header: everything before the first menu entry
sudo cat "$conf" > "$tmp/old"
python3 - "$tmp/old" "$tmp/block" > "$tmp/new" <<'EOF'
import re, sys
old = open(sys.argv[1]).read().splitlines()
block = open(sys.argv[2]).read().rstrip("\n").splitlines()
BEGIN, END = "# >>> lucid theme (limine-lucid/apply.sh) >>>", "# <<< lucid theme <<<"
managed = {l.split(":", 1)[0].strip().lower() for l in block if ":" in l and not l.startswith("#")}
# Limine accepts both spellings; drop the other one too, and an old wallpaper
# even when this run sets none
ALIAS = {"colour": "color", "color": "colour"}
for k in list(managed):
    for a, b in ALIAS.items():
        if a in k:
            managed.add(k.replace(a, b))
managed |= {"wallpaper", "wallpaper_style", "term_margin", "term_margin_gradient"}
if sum(l.strip() == BEGIN for l in old) != sum(l.strip() == END for l in old):
    sys.exit("apply: the lucid theme markers in limine.conf are not paired; fix them by hand first")

first = next((i for i, l in enumerate(old) if l.lstrip().startswith("/")), len(old))
head, rest = old[:first], old[first:]
# the theme this replaces (credited in the backup, /boot/limine.conf.pre-lucid)
OLD_THEME = ("# CachyOS Limine theme", "# Author: diegons490")
out, skip, at = [], False, None
for l in head:
    if l.strip() == BEGIN:
        skip = True; at = len(out) if at is None else at; continue
    if l.strip() == END: skip = False; continue
    if skip: continue
    if l.strip().startswith(OLD_THEME):
        at = len(out) if at is None else at; continue
    key = l.split(":", 1)[0].strip().lower() if ":" in l and not l.lstrip().startswith("#") else None
    if key in managed:                   # our block sets it now
        at = len(out) if at is None else at; continue
    out.append(l)
if at is None:
    # keep the machine-id comment right above the entries, where the entry tool wrote it
    at = next((i for i, l in enumerate(out) if l.strip().startswith("comment: machine-id")), len(out))
new = [BEGIN] + block + [END]
before, after = out[:at], out[at:]
while before and not before[-1].strip(): before.pop()
while after and not after[0].strip(): after.pop(0)
while after and not after[-1].strip(): after.pop()
# no blank line added between the header and the entries, as the entry tool wrote it
res = before + ([""] if before else []) + new + [""] + after if after else before + ([""] if before else []) + new + [""]
print("\n".join(res + rest))
EOF

if [ "$dry" = yes ]; then
    echo "--- header after the change (dry run, nothing written) ---"
    awk '/^[[:space:]]*\//{exit} {print}' "$tmp/new"
    echo "--- diff ---"
    diff -u "$tmp/old" "$tmp/new" || true
    exit 0
fi

# the menu entries (from the first "/" line on) must come through byte for byte
entries() { awk 'f || /^[[:space:]]*\//{f=1; print}' "$1"; }
entries "$tmp/old" > "$tmp/old.entries"
entries "$tmp/new" > "$tmp/new.entries"
if ! cmp -s "$tmp/old.entries" "$tmp/new.entries" || [ ! -s "$tmp/new.entries" ]; then
    echo "apply: the boot entries would change; nothing written" >&2
    exit 1
fi

[ -f "$conf.pre-lucid" ] || sudo cp "$conf" "$conf.pre-lucid"   # the original, kept once
sudo cp "$conf" "$conf.bak"                                     # the config before this run
if [ "$use_wall" = yes ]; then
    sudo install -m 644 "$tmp/$wall_name" "/boot/$wall_name"
fi
sudo install -m 644 "$tmp/new" "$conf.new"
sudo mv "$conf.new" "$conf"
sync

# a config checksum enrolled in the Limine binary must match the new file
if grep -qs '^ENABLE_ENROLL_LIMINE_CONFIG=.*yes' /etc/default/limine; then
    sudo limine-enroll-config
fi
echo "Limine themed. Before this run: $conf.bak, original: $conf.pre-lucid"
