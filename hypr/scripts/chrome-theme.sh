#!/bin/sh
# Hyprland only: give Chrome Lucid's surface colour instead of iNiR's.
# Chrome builds its theme from one colour, the BrowserThemeColor policy, and repaints
# ~5 s after the policy file changes. iNiR writes the same file under niri (40-chrome.sh).
# Usage: chrome-theme.sh          -> apply once, then re-apply whenever Lucid's palette changes
#        chrome-theme.sh --once   -> apply once and exit
SCHEME="$HOME/.cache/lucid/colours.json"
POLICY="/etc/opt/chrome/policies/managed/ii-theme.json"

apply() {
    colour=$(jq -r '.colors.surface.default.color // empty | ltrimstr("#")' "$SCHEME" 2>/dev/null) || return
    [ -n "$colour" ] || return
    new=$(printf '{"BrowserThemeColor": "#%s", "BackgroundModeEnabled": false}' "$colour")
    [ "$(cat "$POLICY" 2>/dev/null)" = "$new" ] || printf '%s\n' "$new" > "$POLICY"
}

apply
[ "$1" = "--once" ] && exit 0

last=$(stat -c %Y "$SCHEME" 2>/dev/null)
while sleep 5; do
    now=$(stat -c %Y "$SCHEME" 2>/dev/null)
    [ "$now" != "$last" ] && { last=$now; apply; }
done
