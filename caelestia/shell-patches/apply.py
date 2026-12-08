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

sys.exit(1 if failed else 0)
