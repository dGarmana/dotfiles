#!/bin/sh
# Hyprland only: make GTK 3/4 apps use Lucid's colours.
# Lucid writes ~/.config/gtk-{3,4}.0/colors.css on every theme change but never touches
# gtk.css, which iNiR (niri) rewrites with its own colours. So at Hyprland login point
# gtk.css back at Lucid's colors.css (old file kept as gtk.css.inir).
for d in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
    [ -f "$d/colors.css" ] || continue
    line='@import url("colors.css");'
    [ "$(cat "$d/gtk.css" 2>/dev/null)" = "$line" ] && continue
    [ -f "$d/gtk.css" ] && cp "$d/gtk.css" "$d/gtk.css.inir"
    printf '%s\n' "$line" > "$d/gtk.css"
done
