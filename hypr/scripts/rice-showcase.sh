#!/bin/sh
# Ricing showcase: three terminals tiled in the "showcase" special workspace
# (window rule + Super+Shift+A toggle live in hypr-user.lua). Run by the first toggle (--first), or by hand any time.
#   fetch | btop (full height)
#   usage |
# btop and the usage panel are coloured from Lucid's palette (btop-lucid-theme.py).
# Only (re)opens the ones that aren't open yet, so closing one and re-running brings just that one back.
# --first: do nothing if any showcase window is already open
[ "$1" = "--first" ] && hyprctl clients -j | grep -q '"class": "showcase-' && exit 0
has() { hyprctl clients -j | grep -q "\"class\": \"showcase-$1\""; }
# open a terminal and wait until its window exists
k() { c=$1; shift; has "$c" && return
      uwsm app -- kitty --class "showcase-$c" "$@" >/dev/null 2>&1 &
      n=0; while ! has "$c" && [ $n -lt 50 ]; do sleep 0.1; n=$((n + 1)); done; }
# dwindle splits the focused window: the next one opens below fetch
below_fetch() { has fetch && hyprctl dispatch 'hl.dsp.focus({ window = "class:showcase-fetch" })' >/dev/null \
                 && hyprctl dispatch 'hl.dsp.layout("preselect d")' >/dev/null; }

rt="${XDG_RUNTIME_DIR:-/tmp}"
~/.config/hypr/scripts/btop-lucid-theme.py 2>/dev/null
sed "s|^color_theme = .*|color_theme = \"$rt/btop-lucid.theme\"|; s|^theme_background = .*|theme_background = false|" \
    ~/.config/btop/btop.conf > "$rt/btop-lucid.conf"

k fetch fish -C fastfetch                       # stays a normal shell after the fetch
has fetch && hyprctl dispatch 'hl.dsp.focus({ window = "class:showcase-fetch" })' >/dev/null
k btop  btop -c "$rt/btop-lucid.conf"           # splits right of fetch, full height
below_fetch
k usage ~/.config/hypr/scripts/ai-usage.py      # Claude / Codex / Antigravity usage, below fetch
