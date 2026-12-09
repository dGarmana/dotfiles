#!/bin/sh
# Run once with sudo: stops fprintd around sleep, USB-resets the Elan MOC sensor on
# resume, keeps it out of USB runtime autosuspend, and adds a recover unit.
set -eu
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
user=${SUDO_USER:-}
case "$user" in
    ''|*[!A-Za-z0-9._-]*) echo "run it as: sudo sh fprint-fix/install.sh (from your desktop user)" >&2; exit 1 ;;
esac

# 1. /usr/local/bin/fprint-reset
cat <<'EOF' > /usr/local/bin/fprint-reset
#!/bin/sh
# Reset the Elan MOC fingerprint sensor (04f3:0c82) and safely stop/unmask fprintd.
# Uses a runtime mask during suspend and USB reset so D-Bus calls from PAM/lockscreen
# cannot respawn fprintd mid-suspend or mid-reset.

VID=04f3
PID=0c82
MODE="${1:-reset}"

find_dev() {
  for d in /sys/bus/usb/devices/*; do
    if [ "$(cat "$d/idVendor" 2>/dev/null)" = "$VID" ] && [ "$(cat "$d/idProduct" 2>/dev/null)" = "$PID" ]; then
      echo "$d"
      return 0
    fi
  done
  return 1
}

if [ "$MODE" = "pre" ]; then
  systemctl mask --runtime fprintd.service >/dev/null 2>&1 || true
  systemctl stop fprintd.service >/dev/null 2>&1 || true
  echo "fprint-reset: masked and stopped fprintd before sleep"
  exit 0
fi

# Ensure fprintd is always unmasked on exit in post/reset mode
trap 'systemctl unmask --runtime fprintd.service >/dev/null 2>&1 || true' EXIT INT TERM

systemctl mask --runtime fprintd.service >/dev/null 2>&1 || true
systemctl stop fprintd.service >/dev/null 2>&1 || true

dev="$(find_dev || true)"
if [ -z "$dev" ]; then
  echo "fprint-reset: sensor $VID:$PID not found" >&2
  exit 0
fi

echo 0 > "$dev/authorized"
sleep 1
echo 1 > "$dev/authorized"
sleep 1
echo on > "$dev/power/control" 2>/dev/null || true

systemctl unmask --runtime fprintd.service >/dev/null 2>&1 || true
trap - EXIT INT TERM
echo "fprint-reset: reset $(basename "$dev") and unmasked fprintd"
EOF
chmod 0755 /usr/local/bin/fprint-reset

# 2. /etc/systemd/system/fprintd-suspend.service (mask + stop before sleep)
cat <<'EOF' > /etc/systemd/system/fprintd-suspend.service
[Unit]
Description=Mask and stop fprintd before sleep to prevent mid-suspend USB scan
Before=sleep.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/fprint-reset pre

[Install]
WantedBy=sleep.target
EOF

# 3. /etc/systemd/system/fprintd-resume.service (USB reset while masked, then unmask)
cat <<'EOF' > /etc/systemd/system/fprintd-resume.service
[Unit]
Description=Reset Elan MOC fingerprint sensor after resume and unmask fprintd
After=suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/fprint-reset post

[Install]
WantedBy=suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
EOF

# 4. /etc/udev/rules.d/99-elan-fingerprint.rules
# Prevents 2-second USB runtime autosuspend from causing a USB port reset when fprintd opens 04f3:0c82
# (captured at 09:49:54: runtime-suspend wake reset caused fpi_ssm_mark_failed assertion and wedged fprintd).
cat <<'EOF' > /etc/udev/rules.d/99-elan-fingerprint.rules
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="04f3", ATTR{idProduct}=="0c82", ATTR{power/control}="on"
EOF

# 5. /etc/systemd/system/fprintd-recover.service (on-demand USB reset + fprintd restart)
# Available if the Elan MOC driver trips `fpi_ssm_mark_failed` on open and leaves the sensor "already claimed".
# Skipped while fprintd is runtime-masked (the suspend/resume window handled by the units above).
cat <<'EOF' > /etc/systemd/system/fprintd-recover.service
[Unit]
Description=Recover wedged fprintd (Elan MOC sensor reset)
ConditionPathExists=!/run/systemd/system/fprintd.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/fprint-reset reset
EOF

# 6. /etc/polkit-1/rules.d/50-fprintd-recover.rules (let the desktop user start only that unit)
install -d -m 0755 /etc/polkit-1/rules.d
sed "s/@USER@/$user/g" > /etc/polkit-1/rules.d/50-fprintd-recover.rules <<'EOF'
polkit.addRule(function(action, subject) {
    if (action.id == "org.freedesktop.systemd1.manage-units" &&
        action.lookup("unit") == "fprintd-recover.service" &&
        action.lookup("verb") == "start" &&
        subject.user == "@USER@" && subject.local && subject.active) {
        return polkit.Result.YES;
    }
});
EOF
chmod 0644 /etc/polkit-1/rules.d/50-fprintd-recover.rules

systemctl daemon-reload
systemctl enable fprintd-suspend.service fprintd-resume.service
udevadm control --reload-rules
udevadm trigger --subsystem-match=usb --attr-match=idVendor=04f3 --attr-match=idProduct=0c82

# 7. Reset the sensor now to clear the wedged fprintd state
/usr/local/bin/fprint-reset reset
