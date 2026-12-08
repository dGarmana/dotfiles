#!/usr/bin/env python3
"""Fetch current weather for the Caelestia SDDM login screen's top-left card (replaces "Good afternoon").

Same sources as Caelestia's own weather: location from ip-api.com (by IP, nothing stored in git),
weather from Open-Meteo. Runs as root from sddm-weather.timer (boot + every 30 min).
Air quality (US AQI) from Open-Meteo's air-quality API; left out if that request fails.
Writes <theme>/config/welcome.json: {"desc", "icon", "temp", "feels", "high", "low", "aqi", "aqiLabel", "place", "time"}. On any failure the old file is kept,
so the login screen shows the last known weather ("as of HH:MM") when offline.
Also (re)installs the patched WelcomeText.qml and the clock colon patch (components/MainClock.qml: "19:43"
instead of "1943") if a theme update replaced them.
"""
import json, os, shutil, tempfile, time, urllib.request

THEME = "/usr/share/sddm/themes/caelestia"
OUT = os.path.join(THEME, "config/welcome.json")
QML_SRC = "/usr/local/share/sddm-extras/WelcomeText.qml"
QML_DST = os.path.join(THEME, "widgets/WelcomeText.qml")

# Same condition names and Material Symbols icons as Caelestia's own weather (services/Weather.qml, Icons.qml),
# so the login card matches the lock screen card.
WMO = {0: "Clear", 1: "Clear", 2: "Partly cloudy", 3: "Overcast", 45: "Fog", 48: "Fog",
       51: "Drizzle", 53: "Drizzle", 55: "Drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
       61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Light rain", 67: "Heavy rain",
       71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow",
       80: "Light rain", 81: "Rain", 82: "Heavy rain", 85: "Light snow showers", 86: "Heavy snow showers",
       95: "Thunderstorm", 96: "Thunderstorm with hail", 99: "Thunderstorm with hail"}
ICON = {0: "clear_day", 1: "clear_day", 2: "partly_cloudy_day", 3: "cloud", 45: "foggy", 48: "foggy",
        71: "cloudy_snowing", 73: "cloudy_snowing", 75: "snowing_heavy", 77: "cloudy_snowing",
        85: "cloudy_snowing", 86: "snowing_heavy", 95: "thunderstorm", 96: "thunderstorm", 99: "thunderstorm"}

def icon(code):
    return ICON.get(code, "rainy" if 51 <= code <= 82 else "air")

def aqi_label(a):
    for limit, name in ((50, "Good"), (100, "Moderate"), (150, "Unhealthy for sensitive"),
                        (200, "Unhealthy"), (300, "Very unhealthy")):
        if a <= limit:
            return name
    return "Hazardous"

def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "sddm-weather"})
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.load(r)

def ensure_qml():
    # Install our card if the theme's file differs (theme update restored the original, or we changed the design).
    try:
        want = open(QML_SRC).read()
    except OSError:
        return
    try:
        if open(QML_DST).read() == want:
            return
    except OSError:
        pass
    with open(QML_DST, "w") as f:
        f.write(want)
    os.chmod(QML_DST, 0o644)
    shutil.rmtree("/var/lib/sddm/.cache/sddm-greeter-qt6", ignore_errors=True)  # drop stale QML cache

CLOCK = os.path.join(THEME, "components/MainClock.qml")
CLOCK_PATCHES = [  # (marker, old, new) anchor replacements, applied once each
    ("colonText.implicitWidth",
     "implicitWidth: hourText.implicitWidth + spacer.width + minuteText.implicitWidth",
     "implicitWidth: hourText.implicitWidth + spacer.width + colonText.implicitWidth + spacer.width + minuteText.implicitWidth"),
    ("x: hourText.implicitWidth + spacer.width + colonText.implicitWidth + spacer.width",
     "x: hourText.implicitWidth + spacer.width\n",
     "x: hourText.implicitWidth + spacer.width + colonText.implicitWidth + spacer.width\n"),
    ("sddm-extras: clock colon",
     "        Text {\n            id: minuteText\n",
     "        Text {\n            // sddm-extras: clock colon\n            id: colonText\n\n"
     "            x: hourText.implicitWidth + spacer.width\n            y: -root.calcTopOff(hourMetrics)\n\n"
     "            renderType: Text.NativeRendering\n            font: hourText.font\n"
     "            color: Qt.lighter(config.primary, 1.6)\n            opacity: 0.8\n            text: \":\"\n        }\n\n"
     "        Text {\n            id: minuteText\n"),
]

def ensure_clock():
    try:
        s = open(CLOCK).read()
    except OSError:
        return
    orig = s
    for marker, old, new in CLOCK_PATCHES:
        if marker not in s and s.count(old) == 1:
            s = s.replace(old, new, 1)
    if s != orig:
        with open(CLOCK, "w") as f:
            f.write(s)
        shutil.rmtree("/var/lib/sddm/.cache/sddm-greeter-qt6", ignore_errors=True)

def main():
    ensure_qml()
    ensure_clock()
    loc = get("http://ip-api.com/json?fields=status,city,lat,lon")
    if loc.get("status") != "success":
        raise SystemExit("ip-api lookup failed")
    j = get("https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s"
            "&current=temperature_2m,apparent_temperature,weather_code"
            "&daily=temperature_2m_max,temperature_2m_min&forecast_days=1&timezone=auto" % (loc["lat"], loc["lon"]))
    w, day = j["current"], j["daily"]
    deg = lambda v: f"{round(v)}°C"
    data = {"desc": WMO.get(w["weather_code"], "Unknown"), "icon": icon(w["weather_code"]),
            "temp": deg(w["temperature_2m"]), "feels": deg(w["apparent_temperature"]),
            "high": deg(day["temperature_2m_max"][0]), "low": deg(day["temperature_2m_min"][0]),
            "place": loc.get("city", ""), "time": int(time.time())}
    try:
        a = get("https://air-quality-api.open-meteo.com/v1/air-quality?latitude=%s&longitude=%s"
                "&current=us_aqi" % (loc["lat"], loc["lon"]))["current"]["us_aqi"]
        if a is not None:
            data["aqi"], data["aqiLabel"] = round(a), aqi_label(a)
    except Exception:
        pass
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(OUT), prefix=".welcome.")
    with os.fdopen(fd, "w") as f:
        json.dump(data, f)
    os.chmod(tmp, 0o644)
    os.replace(tmp, OUT)

main()
