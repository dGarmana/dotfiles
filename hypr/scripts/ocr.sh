#!/bin/sh
# Text Extractor (PowerToys-style): select an area, its text goes to the clipboard. Bound to Super+Shift+T.
# grim captures at 2x for better recognition; languages: English + Indonesian if installed (tesseract-data-ind),
# override with OCR_LANG=eng+jpn etc. `ocr.sh --file <png>` reads an existing screenshot instead (upscaled 2x, used
# by the screenshot notification's "Copy text" action in screenshot.py). Notifies via gdbus (notify-send is broken until the next full upgrade).
notify() {
    # "--" so text starting with "-" isn't read as a gdbus option
    gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.Notify -- "Text Extractor" 0 "edit-paste" "$1" "$2" '[]' '{}' 3000 >/dev/null 2>&1
}
# Preview only: whole UTF-8 characters, and no Markdown/HTML that Caelestia would render (links, images, emphasis)
preview() { head -c 120 | iconv -c -f utf-8 -t utf-8 | tr '<>*_`#[]()!' '           '; }

src=
# Freeze the screen while the area is dragged (same as Print in screenshot.py), so subtitles and tooltips hold
# still; grim captures the frozen still. Skipped if hyprpicker is missing. -d: no colour-preview circle.
freeze=
unfreeze() { [ -n "$freeze" ] && kill "$freeze" 2>/dev/null; freeze=; }
if [ "$1" = "--file" ]; then
    src=$2
else
    if command -v hyprpicker >/dev/null; then
        hyprpicker -r -z -d >/dev/null 2>&1 & freeze=$!
        i=0   # wait (max ~1 s) until the still is on screen, so slurp opens on top of it
        until hyprctl layers -j | grep -q '"namespace": "hyprpicker"' || [ $i -ge 33 ]; do sleep 0.03; i=$((i+1)); done
    fi
    geom=$(slurp) || { unfreeze; exit 0; }   # Esc = cancel quietly
fi
langs=$(tesseract --list-langs 2>/dev/null)
lang=${OCR_LANG:-eng$(printf '%s\n' "$langs" | grep -qx ind && echo +ind)}

tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/ocr.XXXXXX")
trap 'unfreeze; rm -rf "$tmp"' EXIT
if [ -n "$src" ]; then
    if ! magick "$src" -resize 200% "$tmp/shot.png" 2>"$tmp/err"; then
        notify "Couldn't read the screenshot" "$(preview < "$tmp/err")"; exit 1
    fi
elif ! grim -s 2 -g "$geom" "$tmp/shot.png" 2>"$tmp/err"; then
    unfreeze
    notify "Screenshot failed" "$(preview < "$tmp/err")"; exit 1
fi
unfreeze   # captured: give the screen back before the (slow) text recognition
if ! tesseract "$tmp/shot.png" "$tmp/out" -l "$lang" --psm 6 2>"$tmp/err"; then
    notify "Text recognition failed ($lang)" "$(grep -v '^Estimating\|^Detected' "$tmp/err" | preview)"; exit 1
fi
text=$(sed -e 's/[[:space:]]*$//' "$tmp/out.txt" | sed -e '/./,$!d')
if [ -z "$(printf '%s' "$text" | tr -d '[:space:]')" ]; then
    notify "No text found" "Try a bigger or sharper area."
    exit 1
fi
if ! printf '%s' "$text" | wl-copy; then
    notify "Couldn't copy to clipboard" "wl-copy failed"; exit 1
fi
lines=$(printf '%s\n' "$text" | wc -l)
notify "Copied $lines line(s)" "$(printf '%s' "$text" | preview)"
