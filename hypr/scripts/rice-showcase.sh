#!/bin/sh
# Ricing showcase: four floating terminals in a 2x2 grid (placed by the "showcase-*" rules in windowrules.lua).
# Run at login from autostart.lua, or by hand any time: ~/.config/hypr/scripts/rice-showcase.sh
k() { c=$1; shift; uwsm app -- kitty --class "showcase-$c" "$@" >/dev/null 2>&1 & }
k fetch  fish -C fastfetch       # stays a normal shell after the fetch
# btop with Caelestia's theme (btop.conf itself is shared with niri, where it uses iNiR's ii-auto theme)
bc="${XDG_RUNTIME_DIR:-/tmp}/btop-caelestia.conf"
sed 's/^color_theme = .*/color_theme = "caelestia"/' ~/.config/btop/btop.conf > "$bc"
sleep 0.3; k btop  btop -c "$bc"
sleep 0.3; k usage  ~/.config/hypr/scripts/ai-usage.py   # Claude / Antigravity / opencode usage
sleep 0.3; k matrix cmatrix -b -u 6
