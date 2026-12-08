#!/bin/sh
# Prints "<health%> <cycles>" for the laptop battery.
# With HP's 80% limit on, firmware reports energy_full as the capped value, so the real health
# is remembered from the last reading taken while the limit was off.
b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1) || exit 0
full=$(cat "$b/energy_full"); design=$(cat "$b/energy_full_design"); cycles=$(cat "$b/cycle_count" 2>/dev/null || echo 0)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/battery-health"
mode=$(cat "/sys/class/firmware-attributes/hp-bioscfg/attributes/Battery Health Manager/current_value" 2>/dev/null)
if [ "$mode" = "Maximize Battery Health Management" ]; then
  pct=$(cat "$cache" 2>/dev/null)
else
  pct=$((full * 100 / design)); echo "$pct" > "$cache"
fi
echo "${pct:-?} $cycles"
