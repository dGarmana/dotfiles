#!/bin/sh
# Install the local Caelestia shell patches + a pacman hook that re-applies them after every caelestia-shell update.
set -e
cd "$(dirname "$0")"
sudo install -o root -g root -m 0755 apply.py /usr/local/bin/caelestia-shell-patches
sudo install -d -o root -g root -m 0755 /usr/local/share/caelestia-shell-patches/diffs
sudo rm -f /usr/local/share/caelestia-shell-patches/diffs/*.patch
sudo install -o root -g root -m 0644 diffs/*.patch /usr/local/share/caelestia-shell-patches/diffs/
sudo install -d -o root -g root -m 0755 /etc/pacman.d/hooks
sudo install -o root -g root -m 0644 caelestia-shell-patches.hook /etc/pacman.d/hooks/caelestia-shell-patches.hook
sudo /usr/bin/python3 -I /usr/local/bin/caelestia-shell-patches
echo "DONE - tell Claude it finished."
