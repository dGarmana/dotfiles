#!/bin/sh
# Ricing showcase: four terminals tiled 2x2 on workspace 10 (lua:grid layout; "showcase-*" rule in windowrules.lua).
# Run at login from autostart.lua, or by hand any time: ~/.config/hypr/scripts/rice-showcase.sh
# Only (re)open the ones that aren't open yet, so closing one and re-running brings just that one back.
open_now=$(hyprctl clients -j)
k() { c=$1; shift; printf '%s' "$open_now" | grep -q "\"class\": \"showcase-$c\"" && return
      uwsm app -- kitty --class "showcase-$c" "$@" >/dev/null 2>&1 & }
k fetch  fish -C fastfetch       # stays a normal shell after the fetch
# btop with Caelestia's theme (btop.conf itself is shared with niri, where it uses iNiR's ii-auto theme)
bc="${XDG_RUNTIME_DIR:-/tmp}/btop-caelestia.conf"
sed 's/^color_theme = .*/color_theme = "caelestia"/' ~/.config/btop/btop.conf > "$bc"
sleep 0.3; k btop  btop -c "$bc"
sleep 0.3; k usage  ~/.config/hypr/scripts/ai-usage.py   # Claude / Antigravity usage (ai-usage.py)
# cmatrix paints its background with ANSI black (color0), a grey in Caelestia's palette, drawn opaque.
# Load Caelestia's colours (no fish here to do it), point color0 at the background and make that colour
# transparent, so the pane gets the same glass as the other three.
bg=$(python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/.local/state/caelestia/scheme.json")))["colours"]["background"])' 2>/dev/null)
seq="$HOME/.local/state/caelestia/sequences.txt"
sleep 0.3; k matrix ${bg:+-o transparent_background_colors=#$bg} sh -c \
  'cat "$1" 2>/dev/null; [ -n "$2" ] && printf "\033]4;0;#%s\033\\" "$2"; exec cmatrix -b -u 6' _ "$seq" "$bg"
