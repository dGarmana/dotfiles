#!/bin/sh
# Run once with sudo: installs power-save, its systemd unit and the udev rule, then applies it.
# Uninstall: sudo ./install.sh --uninstall
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
d=$(dirname "$0")
if [ "$1" = --uninstall ]; then
  /usr/local/bin/power-save ac || true
  systemctl disable power-save.service 2>/dev/null || true
  rm -f /usr/local/bin/power-save /etc/systemd/system/power-save.service /etc/udev/rules.d/99-power-save.rules
  systemctl daemon-reload; udevadm control --reload
  echo removed; exit 0
fi
install -o root -g root -m 755 "$d/power-save" /usr/local/bin/power-save
install -o root -g root -m 644 "$d/power-save.service" /etc/systemd/system/power-save.service
install -o root -g root -m 644 "$d/99-power-save.rules" /etc/udev/rules.d/99-power-save.rules
systemctl daemon-reload
udevadm control --reload
systemctl enable power-save.service
systemctl start power-save.service
/usr/local/bin/power-save status
