#!/bin/sh
# Make GTK 3/4 apps use Lucid's colours.
# Lucid writes ~/.config/gtk-{3,4}.0/colors.css on every theme change; point
# gtk.css at it (saving any previous gtk.css as gtk.css.pre-lucid).
for d in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
    [ -f "$d/colors.css" ] || continue
    line='@import url("colors.css");'
    [ "$(cat "$d/gtk.css" 2>/dev/null)" = "$line" ] && continue
    [ -f "$d/gtk.css" ] && cp "$d/gtk.css" "$d/gtk.css.pre-lucid"
    printf '%s\n' "$line" > "$d/gtk.css"
done
