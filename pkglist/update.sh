#!/bin/sh
# Refresh the lists of explicitly installed packages.
# Restore on a fresh install:
#   sudo pacman -S --needed - < pkglist/native.txt
#   paru -S --needed - < pkglist/foreign.txt
# foreign.txt is everything not from a sync repo: mostly AUR, but also local
# packages (inir-deps from ~/.local/src/inir, ai.storyteller.*) that paru can't fetch.
cd "$(dirname "$0")" || exit 1
pacman -Qqen > native.txt
pacman -Qqem > foreign.txt
echo "native: $(wc -l < native.txt), foreign: $(wc -l < foreign.txt)"
