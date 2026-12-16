#!/bin/sh
# plymouth-lucid/install.sh [--preview] [--no-default]
# Renders the Lucid boot animation in the current Lucid colours, installs it as
# the Plymouth theme "lucid" and rebuilds the initramfs. Run it again after a
# theme change to repaint the boot splash. --preview only writes a GIF.
# Undo: sudo plymouth-set-default-theme -R cachyos
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dest=/usr/share/plymouth/themes/lucid
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT

case "${1:-}" in
    ""|--preview|--no-default) ;;
    *) echo "unknown option: $1 (use --preview or --no-default)" >&2; exit 2 ;;
esac

if [ "${1:-}" = "--preview" ]; then
    gif=${XDG_RUNTIME_DIR:-/tmp}/plymouth-lucid-preview.gif
    python3 "$here/render.py" "$build/frames" --gif "$gif"
    echo "preview: $gif"
    exit 0
fi

python3 "$here/render.py" "$build/frames"   # as you, so it reads your palette
cp "$here/lucid.plymouth" "$build/frames/"
intro=$(ls "$build/frames" | grep -c '^intro-')
loop=$(ls "$build/frames" | grep -c '^loop-')
sed "s/@INTRO@/$intro/; s/@LOOP@/$loop/" "$here/lucid.script" > "$build/frames/lucid.script"

sudo install -d "$dest"
sudo rm -f "$dest"/intro-*.png "$dest"/loop-*.png
sudo install -m 644 "$build/frames/"* "$dest/"

if [ "${1:-}" = "--no-default" ]; then
    echo "Installed to $dest (default theme unchanged)."
else
    # -R rebuilds the initramfs so the next boot uses it
    sudo plymouth-set-default-theme -R lucid
    echo "Lucid is the boot splash now. Back to CachyOS: sudo plymouth-set-default-theme -R cachyos"
fi
