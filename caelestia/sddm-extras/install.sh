#!/bin/sh
# Install the Caelestia SDDM login screen extras:
#  - top-left card: weather instead of "Good afternoon" (sddm-weather.timer: boot + every 30 min)
#  - top-right card: fastfetch system info instead of a random quote (sddm-fastfetch.service at boot)
# Both re-apply themselves if a theme update overwrites their files.
set -e
cd "$(dirname "$0")"
sudo install -o root -g root -m 0755 sddm-fastfetch.py /usr/local/bin/sddm-fastfetch
sudo install -o root -g root -m 0755 sddm-weather.py   /usr/local/bin/sddm-weather
sudo install -d -o root -g root -m 0755 /usr/local/share/sddm-extras
sudo install -o root -g root -m 0644 WelcomeText.qml   /usr/local/share/sddm-extras/WelcomeText.qml
sudo install -o root -g root -m 0644 sddm-fastfetch.service sddm-weather.service sddm-weather.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable sddm-fastfetch.service sddm-weather.timer
sudo systemctl start sddm-fastfetch.service sddm-weather.service sddm-weather.timer
echo
echo "weather:   $(cat /usr/share/sddm/themes/caelestia/config/welcome.json 2>/dev/null)"
echo "fastfetch: $(head -c 120 /usr/share/sddm/themes/caelestia/config/quotes.json)"
echo "DONE - tell Claude it finished."
