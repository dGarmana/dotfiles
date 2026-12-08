#!/usr/bin/env python3
"""Fetch current weather for the Caelestia SDDM login screen's top-left card (replaces "Good afternoon").

Same sources as Caelestia's own weather: location from ip-api.com (by IP, nothing stored in git),
weather from Open-Meteo. Runs as root from sddm-weather.timer (boot + every 30 min).
Air quality (US AQI) from Open-Meteo's air-quality API; left out if that request fails.
Writes <theme>/config/welcome.json: {"icon", "line1", "aqi", "aqiLabel", "place", "time"}. On any failure the old file is kept,
so the login screen shows the last known weather ("as of HH:MM") when offline.
Also (re)installs the patched WelcomeText.qml if a theme update replaced it.
"""
import json, os, shutil, tempfile, time, urllib.request

THEME = "/usr/share/sddm/themes/caelestia"
OUT = os.path.join(THEME, "config/welcome.json")
QML_SRC = "/usr/local/share/sddm-extras/WelcomeText.qml"
QML_DST = os.path.join(THEME, "widgets/WelcomeText.qml")
MARKER = "sddm-extras weather card"

WMO = {0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Cloudy", 45: "Fog", 48: "Fog",
       51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
       61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
       71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
       80: "Light showers", 81: "Showers", 82: "Heavy showers", 85: "Snow showers", 86: "Snow showers",
       95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm"}

# Material Symbols Rounded ligature names (the theme already ships/uses that font)
def icon(code, day):
    if code == 0:
        return "clear_day" if day else "clear_night"
    if code in (1, 2):
        return "partly_cloudy_day" if day else "partly_cloudy_night"
    if code == 3:
        return "cloud"
    if code in (45, 48):
        return "foggy"
    if code in (71, 73, 75, 77, 85, 86):
        return "weather_snowy"
    if code in (95, 96, 99):
        return "thunderstorm"
    if code >= 51:
        return "rainy"
    return "cloud"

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
    try:
        if MARKER in open(QML_DST).read():
            return
    except OSError:
        pass
    if os.path.exists(QML_SRC):
        shutil.copyfile(QML_SRC, QML_DST)
        os.chmod(QML_DST, 0o644)
        shutil.rmtree("/var/lib/sddm/.cache/sddm-greeter-qt6", ignore_errors=True)  # drop stale QML cache

def main():
    ensure_qml()
    loc = get("http://ip-api.com/json?fields=status,city,lat,lon")
    if loc.get("status") != "success":
        raise SystemExit("ip-api lookup failed")
    w = get("https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s"
            "&current=temperature_2m,weather_code,is_day&timezone=auto" % (loc["lat"], loc["lon"]))["current"]
    data = {"icon": icon(w["weather_code"], w.get("is_day", 1)),
            "line1": f"{round(w['temperature_2m'])}°  {WMO.get(w['weather_code'], 'Weather')}",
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
