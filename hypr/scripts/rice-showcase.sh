#!/bin/sh
# Ricing showcase: four terminals tiled 2x2 in the "showcase" special workspace
# (window rule + Super+Shift+A toggle live in hypr-user.lua). Run at login, or by hand any time.
#   fetch | btop
#   usage | matrix
# Only (re)opens the ones that aren't open yet, so closing one and re-running brings just that one back.
has() { hyprctl clients -j | grep -q "\"class\": \"showcase-$1\""; }
# open a terminal and wait until its window exists
k() { c=$1; shift; has "$c" && return
      uwsm app -- kitty --class "showcase-$c" "$@" >/dev/null 2>&1 &
      n=0; while ! has "$c" && [ $n -lt 50 ]; do sleep 0.1; n=$((n + 1)); done; }
# dwindle splits the focused window: next one opens below fetch
below_fetch() { has fetch && hyprctl dispatch 'hl.dsp.focus({ window = "class:showcase-fetch" })' >/dev/null \
                 && hyprctl dispatch 'hl.dsp.layout("preselect d")' >/dev/null; }

k fetch  fish -C fastfetch       # stays a normal shell after the fetch
k btop   btop                    # splits right of fetch
k matrix cmatrix -b -u 6         # splits below btop
below_fetch
k usage  ~/.config/hypr/scripts/ai-usage.py   # Claude / Antigravity usage, below fetch
