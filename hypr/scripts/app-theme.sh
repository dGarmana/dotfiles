#!/bin/sh
# Qt/KDE/GTK apps (Dolphin, qt6ct apps, GTK) in Caelestia's colours while in Hyprland.
# Reuses iNiR's own writer (quickshell/inir/scripts/colors/apply-gtk-theme.sh: kdeglobals, Darkly.colors,
# qt5ct/qt6ct palette, GTK css) by feeding it Caelestia's scheme as iNiR's colors.json in a temp state dir.
# Runs at Hyprland login (after a niri session iNiR's colours would still be there) and from
# caelestia/cli.json's theme postHook on every colour change. In niri, iNiR rewrites everything with its own.
set -eu
[ "${XDG_CURRENT_DESKTOP:-}" = "Hyprland" ] || exit 0
inir_writer="$HOME/.config/quickshell/inir/scripts/colors/apply-gtk-theme.sh"
scheme="$HOME/.local/state/caelestia/scheme.json"
[ -x "$inir_writer" ] && [ -f "$scheme" ] || { echo "app-theme: missing $inir_writer or $scheme" >&2; exit 0; }

# Share iNiR's real lock (the temp XDG_STATE_HOME below would give the writer a private one), so this never
# overlaps iNiR's own runs or another app-theme.sh while kdeglobals/Darkly.colors are being rewritten.
lockdir="$HOME/.local/state/quickshell/user/generated"
mkdir -p "$lockdir"
exec 8>"$lockdir/app-theme.lock"
flock -w 30 8 || { echo "app-theme: lock busy, skipping" >&2; exit 0; }

tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/app-theme.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
gen="$tmp/quickshell/user/generated"
mkdir -p "$gen"
# Caelestia: {"mode":"dark","colours":{"onBackground":"f9e0d9",...}} → iNiR: {"on_background":"#f9e0d9",...}
python3 -I - "$scheme" "$gen" <<'PY'
import json, re, sys
s = json.load(open(sys.argv[1]))
snake = lambda k: re.sub(r"(?<!^)(?=[A-Z])", "_", k).lower()
json.dump({snake(k): "#" + v.lstrip("#") for k, v in s["colours"].items()}, open(sys.argv[2] + "/colors.json", "w"))
json.dump({"mode": s.get("mode", "dark")}, open(sys.argv[2] + "/theme-meta.json", "w"))
PY
XDG_STATE_HOME="$tmp" "$inir_writer"
# Papirus folder icons in the same accent (user-dir overrides, no root): hypr/scripts/folder-colors.py
python3 -I "$(dirname "$0")/folder-colors.py" || echo "app-theme: folder-colors failed" >&2
