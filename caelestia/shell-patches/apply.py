#!/usr/bin/env python3
"""Local patches to Caelestia shell (/etc/xdg/quickshell/caelestia). Idempotent; run as root.

Installed as /usr/local/bin/caelestia-shell-patches and run by the pacman hook
caelestia-shell-patches.hook after every caelestia-shell install/upgrade.
Usage: apply.py [SHELL_DIR]    (default /etc/xdg/quickshell/caelestia)
Prints OK / already / FAILED per patch; exit 1 if any FAILED (upstream changed the anchor code).

Patches:
  weather-aqi     services/Weather.qml: fetch US AQI (Open-Meteo air quality) next to the weather -> Weather.aqi / aqiLabel
  lock-aqi        modules/lock/weather/BriefInfo.qml: "AQI 171 • Unhealthy" line on the lock screen weather card
  lock-feelslike  modules/lock/weather/BriefInfo.qml: upstream bug, "Feels like" showed the real temperature
  lock-colon      modules/lock/center/Clock.qml: "14:50" instead of "14 50" on the lock screen
  bar-colon       modules/bar/components/Clock.qml: sideways ":" (two small dots) between the stacked hour and minute

Diff patches (diffs/*.patch, unified diffs against the stock files, applied with `patch -p1`; each one is all-or-nothing):
  media-audio-info(-script)  music panel audio-format chips + scripts/audioinfo.py
  battery-popup              bar battery popup: health/cycles, wattage, 80% limit switch, top CPU apps
  battery-dashboard          dashboard battery tank: health + cycles, wattage
  audio-app-mixer            bar volume popup: per-app sliders
  osd-app-sliders            volume OSD: Android-style "more" button with per-app sliders
  notifs-auto-dnd            hide notification popups while screen sharing
  active-window-unread-suffix  bar active window: drop trailing " – (N)" unread counts in compact mode
Diffs are read from ./diffs next to this script if present (repo checkout), else /usr/local/share/caelestia-shell-patches/diffs.
They apply with no fuzz (-F0), so changed upstream context FAILS instead of landing in the wrong place.
A diff is either fully applied ("already") or applies to the stock file ("OK"); an OLDER version of a diff is neither,
so after changing a diff, reinstall caelestia-shell (stock files) and delete scripts/audioinfo.py before applying.
"""
import os, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "/etc/xdg/quickshell/caelestia"
failed = False

def patch(name, rel, marker, old, new):
    global failed
    p = os.path.join(ROOT, rel)
    try:
        s = open(p).read()
    except OSError as e:
        print(f"FAILED  {name}: {e}"); failed = True; return
    if marker in s:
        print(f"already {name}"); return
    if s.count(old) != 1:
        print(f"FAILED  {name}: anchor found {s.count(old)}x in {rel}"); failed = True; return
    tmp = p + ".shellpatch.tmp"
    with open(tmp, "w") as f:
        f.write(s.replace(old, new, 1))
    os.chmod(tmp, os.stat(p).st_mode & 0o777)
    os.replace(tmp, p)
    print(f"OK      {name}")

patch("weather-aqi", "services/Weather.qml", "shell-patches: aqi",
'''    readonly property string feelsLike: formatTemp(cc?.feelsLikeC)
''',
'''    readonly property string feelsLike: formatTemp(cc?.feelsLikeC)
    // shell-patches: aqi (US AQI from Open-Meteo air quality, -1 = unknown)
    property int aqi: -1
    readonly property string aqiLabel: aqi < 0 ? "" : aqi <= 50 ? "Good" : aqi <= 100 ? "Moderate" : aqi <= 150 ? "Unhealthy for sensitive" : aqi <= 200 ? "Unhealthy" : aqi <= 300 ? "Very unhealthy" : "Hazardous"
''')

patch("weather-aqi-fetch", "services/Weather.qml", "shell-patches: aqi fetch",
'''        Requests.get(url, text => {
            const json = JSON.parse(text);
            if (!json.current || !json.daily)
''',
'''        // shell-patches: aqi fetch
        const [aqLat, aqLon] = loc.split(",").map(s => s.trim());
        Requests.get(`https://air-quality-api.open-meteo.com/v1/air-quality?latitude=${aqLat}&longitude=${aqLon}&current=us_aqi`, aqText => {
            try {
                const v = JSON.parse(aqText)?.current?.us_aqi;
                aqi = (v === null || v === undefined) ? -1 : Math.round(v);
            } catch (e) {}
        });

        Requests.get(url, text => {
            const json = JSON.parse(text);
            if (!json.current || !json.daily)
''')

patch("lock-feelslike", "modules/lock/weather/BriefInfo.qml", 'arg(Weather.feelsLike)',
'''        text: Tr.tr("Feels like %1").arg(Weather.temp)''',
'''        text: Tr.tr("Feels like %1").arg(Weather.feelsLike)''')

patch("lock-aqi", "modules/lock/weather/BriefInfo.qml", "shell-patches: lock aqi",
'''        text: Tr.tr("Feels like %1").arg(Weather.feelsLike)
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.large
    }
''',
'''        text: Tr.tr("Feels like %1").arg(Weather.feelsLike)
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.large
    }

    StyledText {
        // shell-patches: lock aqi
        visible: Weather.aqi >= 0 && root.rootHeight > Tokens.sizes.lock.showWeatherDetailsHeight
        Layout.alignment: Qt.AlignHCenter
        animate: true
        text: "AQI " + Weather.aqi + " • " + Weather.aqiLabel
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.large
    }
''')

patch("lock-colon-width", "modules/lock/center/Clock.qml", "colon.implicitWidth",
'''    implicitWidth: hours.implicitWidth + minutes.implicitWidth + Tokens.spacing.small
''',
'''    implicitWidth: hours.implicitWidth + colon.implicitWidth + minutes.implicitWidth + Tokens.spacing.small * 3
''')

patch("lock-colon", "modules/lock/center/Clock.qml", "shell-patches: lock colon",
'''    StyledText {
        id: minutes
''',
'''    StyledText {
        // shell-patches: lock colon
        id: colon

        x: hours.implicitWidth + Tokens.spacing.small
        y: -root.calcTopOff(hourMetrics)
        text: ":"
        color: Colours.palette.m3primary
        opacity: 0.8
        font: hours.font
    }

    StyledText {
        id: minutes
''')

patch("bar-colon", "modules/bar/components/Clock.qml", "shell-patches: bar colon",
'''        StyledText {
            Layout.topMargin: -parent.spacing - 4
            Layout.alignment: Qt.AlignHCenter
            text: Time.minuteStr
''',
'''        // shell-patches: bar colon (a sideways ":" - two small dots - so the stacked clock stays compact)
        Row {
            Layout.topMargin: -parent.spacing + 2
            Layout.alignment: Qt.AlignHCenter
            spacing: 4

            Repeater {
                model: 2

                StyledRect {
                    implicitWidth: 4
                    implicitHeight: 4
                    radius: 2
                    color: root.colour
                }
            }
        }

        StyledText {
            Layout.topMargin: -parent.spacing + 2
            Layout.alignment: Qt.AlignHCenter
            text: Time.minuteStr
''')

import glob, subprocess

def diffpatch(path):
    global failed
    name = os.path.basename(path)[:-len(".patch")]
    def run(*args):
        with open(path) as f:
            return subprocess.run(["patch", "-d", ROOT, "-p1", "-s", "-f", "--no-backup-if-mismatch", *args],
                                  stdin=f, capture_output=True).returncode == 0
    # "already" check allows normal fuzz: a later diff (e.g. unread-badge) may edit lines right next to this one.
    # Applying uses no fuzz, so changed upstream context FAILS instead of landing in the wrong place.
    if run("-R", "--dry-run"):
        print(f"already {name}")
    elif run("-N", "-F0", "--dry-run") and run("-N", "-F0"):
        print(f"OK      {name}")
    else:
        print(f"FAILED  {name}: upstream changed the patched code"); failed = True

here = os.path.dirname(os.path.realpath(__file__))
# The diffs next to this script win (repo checkout, for previews); the installed copy has none there.
for d in (os.path.join(here, "diffs"), "/usr/local/share/caelestia-shell-patches/diffs"):
    if os.path.isdir(d):
        for p in sorted(glob.glob(os.path.join(d, "*.patch"))):
            diffpatch(p)
        break

sys.exit(1 if failed else 0)
