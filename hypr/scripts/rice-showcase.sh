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
sleep 0.3; k matrix cmatrix -b -u 6
