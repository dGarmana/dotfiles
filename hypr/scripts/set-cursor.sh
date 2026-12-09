#!/bin/sh
# Set the cursor theme + size everywhere at once, and apply it live. Linux has no single cursor setting, so each
# reader has its own copy:
#   uwsm/env (Hyprland + apps), environment.d/cursor.conf (systemd user services, niri), GTK 3/4 settings.ini,
#   ~/.icons/default + ~/.local/share/icons/default (X/XWayland fallback), niri config.d/10-input-and-cursor.kdl
#   (iNiR's file; it holds the cursor block; `inir update` may reset it), gsettings. hypr/hypridle-unlock.conf reads
#   the result with --get at unlock time, so it is not edited here (hypridle can't reload its config).
# Usage: set-cursor.sh <theme> [size]   ·   set-cursor.sh --list   ·   set-cursor.sh --get
# Also used by the Caelestia settings page (Wallpaper & style → Cursor), via caelestia/shell-patches.
set -eu
C=${XDG_CONFIG_HOME:-$HOME/.config}

themes() {   # installed themes that actually contain cursors
    for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
        [ -d "$d" ] || continue
        for t in "$d"/*/cursors; do [ -d "$t" ] && basename "$(dirname "$t")"; done
    done | grep -vx default | sort -u
}

case "${1:-}" in
    --list) themes; exit 0 ;;
    --get)  . "$C/environment.d/cursor.conf"; echo "$XCURSOR_THEME $XCURSOR_SIZE"; exit 0 ;;
    ""|-h|--help) sed -n '2,8p' "$0"; exit 1 ;;
esac

theme=$1
size=${2:-$(. "$C/environment.d/cursor.conf"; echo "$XCURSOR_SIZE")}
# names go into sed replacements and unquoted env files: only plain folder names
case $theme in *[!A-Za-z0-9._-]*|"") echo "set-cursor: unsupported theme name '$theme'" >&2; exit 1 ;; esac
themes | grep -Fxq -- "$theme" || { echo "set-cursor: no cursor theme named '$theme' (see --list)" >&2; exit 1; }
case $size in ''|*[!0-9]*) echo "set-cursor: size must be a number" >&2; exit 1 ;; esac
[ "$size" -ge 8 ] && [ "$size" -le 128 ] || { echo "set-cursor: size must be 8-128" >&2; exit 1; }

# sed -i where the file exists (name/size are restricted above, so they can't break the expressions);
# warn when a file's layout changed and nothing matched, instead of claiming success
warned=0
ed() {
    f=$1; shift
    [ -f "$f" ] || return 0
    before=$(cksum < "$f"); sed -i "$@" "$f"
    if [ "$before" = "$(cksum < "$f")" ] && ! grep -Fq -- "$theme" "$f"; then
        echo "set-cursor: nothing matched in $f (layout changed?)" >&2; warned=1
    fi
}

ed "$C/uwsm/env" -e "s|^export HYPRCURSOR_THEME=.*|export HYPRCURSOR_THEME=\"$theme\"|" \
    -e "s|^export HYPRCURSOR_SIZE=.*|export HYPRCURSOR_SIZE=$size|" \
    -e "s|^export XCURSOR_THEME=.*|export XCURSOR_THEME=\"$theme\"|" \
    -e "s|^export XCURSOR_SIZE=.*|export XCURSOR_SIZE=$size|"
ed "$C/environment.d/cursor.conf" -e "s|^XCURSOR_THEME=.*|XCURSOR_THEME=$theme|" -e "s|^XCURSOR_SIZE=.*|XCURSOR_SIZE=$size|"
for g in gtk-3.0 gtk-4.0; do
    ed "$C/$g/settings.ini" -e "s|^gtk-cursor-theme-name=.*|gtk-cursor-theme-name=$theme|" \
        -e "s|^gtk-cursor-theme-size=.*|gtk-cursor-theme-size=$size|"
done
for d in "$HOME/.icons/default" "$HOME/.local/share/icons/default"; do
    ed "$d/index.theme" -e "s|^Inherits=.*|Inherits=$theme|"
done
ed "$C/niri/config.d/10-input-and-cursor.kdl" -e "s|^\(\s*xcursor-theme\) .*|\1 \"$theme\"|" \
    -e "s|^\(\s*xcursor-size\) .*|\1 $size|"

# live
command -v gsettings >/dev/null && {
    gsettings set org.gnome.desktop.interface cursor-theme "$theme"
    gsettings set org.gnome.desktop.interface cursor-size "$size"
} || true
case "${XDG_CURRENT_DESKTOP:-}" in
    *Hyprland*) hyprctl setcursor "$theme" "$size" >/dev/null ;;
    *niri*) : ;;   # niri reloads its config on change
esac
[ $warned = 0 ] || exit 2
echo "cursor: $theme $size (apps started before this keep the old one until restarted)"
