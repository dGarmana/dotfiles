#!/bin/sh
# Run once with sudo: installs the helper + a sudoers rule for just this command, then turns the limit on.
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
user=${SUDO_USER:?run via sudo}
install -o root -g root -m 755 "$(dirname "$0")/battery-limit" /usr/local/bin/battery-limit
tmp=$(mktemp)
echo "$user ALL=(root) NOPASSWD: /usr/local/bin/battery-limit on, /usr/local/bin/battery-limit off" > "$tmp"
visudo -cf "$tmp"
install -o root -g root -m 440 "$tmp" /etc/sudoers.d/battery-limit
rm -f "$tmp"
/usr/local/bin/battery-limit on
