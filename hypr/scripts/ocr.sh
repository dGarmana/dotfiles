#!/bin/sh
# Text Extractor (PowerToys-style): select an area, its text goes to the clipboard. Bound to Super+Shift+T.
# grim captures at 2x for better recognition; languages: English + Indonesian if installed (tesseract-data-ind),
# override with OCR_LANG=eng+jpn etc. Notifies via gdbus (notify-send is broken until the next full upgrade).
notify() {
    gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.Notify "Text Extractor" 0 "edit-paste" "$1" "$2" '[]' '{}' 3000 >/dev/null 2>&1
}
geom=$(slurp) || exit 0                      # Esc = cancel quietly
langs=$(tesseract --list-langs 2>/dev/null)
lang=${OCR_LANG:-eng$(printf '%s\n' "$langs" | grep -qx ind && echo +ind)}
text=$(grim -s 2 -g "$geom" - | tesseract stdin stdout -l "$lang" --psm 6 2>/dev/null | sed -e 's/[[:space:]]*$//' | sed -e '/./,$!d')
if [ -z "$(printf '%s' "$text" | tr -d '[:space:]')" ]; then
    notify "No text found" "Try a bigger or sharper area."
    exit 1
fi
printf '%s' "$text" | wl-copy
lines=$(printf '%s\n' "$text" | wc -l)
notify "Copied $lines line(s)" "$(printf '%s' "$text" | head -c 120)"
