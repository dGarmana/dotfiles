#!/bin/sh
# Toggle the music workspace, or pick one app when it has no music windows.
youtube=cinhimbnkkaeohfgghhklpknlkffjgod
apple=blgdilankhbcpipclgpdndahbehalgkh
toggle='hl.dsp.workspace.toggle_special("music")'

: "${XDG_RUNTIME_DIR:?}"
state=$XDG_RUNTIME_DIR/lucid-music-menu
umask 077
mkdir -p "$state" || exit 1
exec 9>"$state/lock"
flock -n 9 || exit 0

# The menu releases the lock while waiting so another press can cancel it.
if [ -f "$state/pid" ]; then
    read -r owner menu < "$state/pid"
    if kill -0 "$owner" 2>/dev/null; then
        [ -z "$menu" ] || kill "$menu" 2>/dev/null
        printf '%s\n' "$owner" > "$state/pid"
        exit 0
    fi
    rm -f "$state/pid"
fi

notify() {
    hyprctl eval "hl.notification.create({ text = \"Music menu: $1\", timeout = 5000 })" >/dev/null
}

active_special() {
    monitors=$(hyprctl monitors -j) || return 1
    printf '%s\n' "$monitors" | jq -er 'first(.[] | select(.focused)) | .specialWorkspace.name // ""'
}

music_windows() {
    clients=$(hyprctl clients -j) || return 1
    printf '%s\n' "$clients" | jq -r --arg yt "$youtube" --arg am "$apple" '
        .[] | (.class // "" | ascii_downcase) as $class
        | select([$yt, $am] | any(. as $id |
            $class == "chrome-\($id)-default" or $class == "crx_\($id)"))
        | select(.address | test("^0x[0-9a-fA-F]+$"))
        | "\(.address) \(.workspace.name != "special:music")"'
}

show_music() {
    while read -r address move; do
        if [ "$move" = true ]; then
            hyprctl dispatch "hl.dsp.window.move({ window = \"address:$address\", workspace = \"special:music\", follow = false })" >/dev/null || return 1
        fi
    done <<EOF
$windows
EOF
    # Show before focusing: focusing a hidden special workspace reveals it.
    active=$(active_special) || return 1
    if [ "$active" != special:music ]; then
        hyprctl dispatch "$toggle" >/dev/null || return 1
    fi
    hyprctl dispatch "hl.dsp.focus({ window = \"address:${windows%% *}\" })" >/dev/null
}

active=$(active_special) || exit 1
if [ "$active" = special:music ]; then
    hyprctl dispatch "$toggle" >/dev/null
    exit $?
fi
windows=$(music_windows) || exit 1
if [ -n "$windows" ]; then
    show_music
    exit $?
fi

if ! command -v fuzzel >/dev/null 2>&1; then
    notify 'Install fuzzel to pick a music app.'
    exit 1
fi

# Only override the palette when every requested Lucid colour is valid.
set --
if palette=$(jq -er '
    def colour($role):
        .colors[$role].default.color
        | if type == "string" and test("^#[0-9a-fA-F]{6}$")
          then ltrimstr("#") + "ff" else error("invalid colour") end;
    "--background-color=" + colour("surface"),
    "--text-color=" + colour("on_surface"),
    "--prompt-color=" + colour("primary"),
    "--selection-color=" + colour("primary"),
    "--selection-text-color=" + colour("on_primary"),
    "--border-color=" + colour("outline")
' "$HOME/.cache/lucid/colours.json" 2>/dev/null); then
    # The validated options contain only fixed names and hex digits.
    set -- $palette
fi

# On-demand focus lets Hyprland receive the key again while fuzzel is up.
fuzzel --dmenu --only-match --no-icons --lines=2 --width=18 --prompt='Music: ' \
    --keyboard-focus=on-demand --override=main.match-counter=no "$@" \
    > "$state/choice" 9>&- <<EOF &
YouTube Music
Apple Music
EOF
menu=$!
printf '%s %s\n' "$$" "$menu" > "$state/pid"
flock -u 9
wait "$menu"
result=$?
flock 9 || exit 1
read -r owner pending < "$state/pid"
read -r choice < "$state/choice"
rm -f "$state/pid" "$state/choice"
# A second press clears the pending PID. Fuzzel uses status 2 for cancellation.
[ "$pending" = "$menu" ] || exit 0
case $result in
    0) ;;
    2) exit 0 ;;
    *)
        notify "Fuzzel failed (exit status $result)."
        exit "$result"
        ;;
esac
case $choice in
    'YouTube Music') app=$youtube ;;
    'Apple Music') app=$apple ;;
    *) exit 0 ;;
esac

# Keep the lock through startup, but let uwsm run independently of it.
uwsm app -- /opt/google/chrome/google-chrome --profile-directory=Default --app-id="$app" 9>&- &
for second in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    windows=$(music_windows) || exit 1
    if [ -n "$windows" ]; then
        show_music
        exit $?
    fi
    [ "$second" -eq 20 ] || sleep 1
done
notify "$choice did not open a window."
exit 1
