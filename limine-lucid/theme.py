#!/usr/bin/env python3
"""Print Limine's global theme options from the current Lucid palette.

    theme.py WALLPAPER(yes|no) WALLPAPER_FILE_NAME

Terminal colours are the ones Lucid gives kitty (kitty/matugen-colors.conf);
accents come from ~/.cache/lucid/colours.json.
"""
import json
import os
import re
import sys

use_wall, wall_name = sys.argv[1] == "yes", sys.argv[2]
home = os.path.expanduser("~")

c = json.load(open(f"{home}/.cache/lucid/colours.json"))["colors"]
col = lambda k: c[k]["dark"]["color"].lstrip("#").lower()

kitty = {}
for line in open(f"{home}/.config/kitty/matugen-colors.conf"):
    m = re.match(r"^(color\d+|foreground|background)\s+#([0-9a-fA-F]{6})", line)
    if m:
        kitty[m[1]] = m[2].lower()

normal = ";".join(kitty[f"color{i}"] for i in range(8))
bright = ";".join(kitty[f"color{i}"] for i in range(8, 16))

lines = [
    "interface_branding: Lucid",
    f"interface_branding_colour: {col('primary')}",
    f"interface_help_colour: {col('on_surface_variant')}",
    f"interface_help_colour_bright: {col('primary')}",
    f"term_palette: {normal}",
    f"term_palette_bright: {bright}",
    f"term_foreground: {col('on_surface')}",
    f"term_foreground_bright: {col('on_surface')}",
    f"term_background_bright: {col('surface_container_high')}",
    f"backdrop: {col('surface')}",
]
if use_wall:
    # TT is transparency: 40 leaves the panel mostly solid, so text stays readable
    lines += [
        f"wallpaper: boot():/{wall_name}",
        "wallpaper_style: stretched",
        f"term_background: 40{col('surface')}",
        "term_margin: 96",
        "term_margin_gradient: 24",
    ]
else:
    lines.append(f"term_background: 00{col('surface')}")
print("\n".join(lines))
