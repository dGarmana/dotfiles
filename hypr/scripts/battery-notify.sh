#!/usr/bin/env bash
# Low-battery watcher for the Hyprland session (iNiR handles this itself under niri).
# Thresholds match iNiR: warn at 20%, critical at 10% and 5%, suspend at 3%.
# Test without a real low battery:  BAT_TEST=4 BAT_TEST_STATUS=Discharging battery-notify.sh --once

BAT=/sys/class/power_supply/BAT0
LOW=20
CRITICAL=10
DANGER=5
SUSPEND=3
INTERVAL=60

last_level=""   # remember which warning was sent, so each one fires once per discharge

check() {
    local cap status
    cap=${BAT_TEST:-$(<"$BAT/capacity")}
    status=${BAT_TEST_STATUS:-$(<"$BAT/status")}

    if [[ $status != "Discharging" ]]; then
        last_level=""
        return
    fi

    if (( cap <= SUSPEND )); then
        notify-send -u critical -a battery "Battery at ${cap}%" "Suspending now to avoid a hard power-off."
        sleep 5
        [[ -n $BAT_TEST ]] && { echo "would suspend"; return; }
        systemctl suspend
    elif (( cap <= DANGER )) && [[ $last_level != danger ]]; then
        notify-send -u critical -a battery "Battery at ${cap}%" "Plug in now. Suspending at ${SUSPEND}%."
        last_level=danger
    elif (( cap <= CRITICAL )) && [[ $last_level != danger && $last_level != critical ]]; then
        notify-send -u critical -a battery "Battery critical: ${cap}%" "Plug in the charger soon."
        last_level=critical
    elif (( cap <= LOW )) && [[ -z $last_level ]]; then
        notify-send -u normal -a battery "Battery low: ${cap}%" "Consider plugging in."
        last_level=low
    fi
}

if [[ $1 == --once ]]; then
    check
    exit 0
fi

while true; do
    check
    sleep "$INTERVAL"
done
