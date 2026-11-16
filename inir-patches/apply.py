#!/usr/bin/env python3
"""Re-apply my local iNiR patches. `inir update` reverts them; run this afterwards, then `inir restart`.

Idempotent: a patch whose marker is already in the file is skipped. If upstream changed the code a
patch anchors on, that patch is reported as FAILED and the file is left untouched.
"""
import os
import re
import sys

HOME = os.path.expanduser("~")
SVC = f"{HOME}/.config/quickshell/inir/services"
PLUG = f"{HOME}/.local/share/inir/plugins/ii"

PATCHES = []


def patch(path, marker, edits, note):
    PATCHES.append((path, marker, edits, note))


# ── services/Battery.qml: health + chargeCycles (M3 battery popup showed NaN / N/A) ──────────────
patch(f"{SVC}/Battery.qml", "Local fix: the M3 battery popup reads Battery.health", [
    ("""    property real percentage: simulating ? simulatedPercentage : root._reading
""", """    property real percentage: simulating ? simulatedPercentage : root._reading
    // Local fix: the M3 battery popup reads Battery.health, which this service never defined (showed NaN).
    // Health in percent (full capacity vs design), from the display device or the first laptop battery.
    readonly property real health: {
        if (simulating) return 100
        const d = UPower.displayDevice
        if (d && d.healthSupported && d.healthPercentage > 0) return d.healthPercentage
        const bats = UPower.devices.values.filter(x => x.isLaptopBattery && x.healthSupported && x.healthPercentage > 0)
        return bats.length ? bats[0].healthPercentage : NaN
    }
    // Local fix: the popup also reads Battery.chargeCycles, never defined either (showed "N/A").
    // UPower doesn't expose the cycle count, so read it from the kernel. Refreshed every 10 min.
    property int chargeCycles: {
        const n = parseInt(cycleCountFile.text())
        return isNaN(n) ? 0 : n
    }
    FileView {
        id: cycleCountFile
        path: "/sys/class/power_supply/BAT0/cycle_count"
    }
    Timer {
        interval: 600000; repeat: true; running: true
        onTriggered: cycleCountFile.reload()
    }
"""),
], "battery health / cycle count")

# ── services/Weather.qml: geoclue WiFi location + district name ──────────────────────────────────
patch(f"{SVC}/Weather.qml", "Local patch: where-am-i isn't on PATH", [
    (re.compile(r'        command: \["[^"]*bash", "-c", "where-am-i [^\n]*\n'),
     """        // Local patch: where-am-i isn't on PATH on Arch, and its first answer is the coarse GeoIP guess;
        // the WiFi (beaconDB) fix arrives seconds later (30 s needed on slow guest WiFi), so take the last pair.
        command: ["/usr/bin/bash", "-c", "/usr/lib/geoclue-2.0/demos/where-am-i -t 30 2>/dev/null | grep -oP '(Latitude|Longitude):\\\\s*\\\\K[\\\\d.-]+' | tail -2 | paste -sd' '"]
"""),
    ("""+ "&lon=" + lon + "&zoom=10&accept-language=" + root.placeLanguage];""",
     """+ "&lon=" + lon + "&zoom=14&accept-language=" + root.placeLanguage];"""),
    ("""                        const city = addr.city || addr.town || addr.village || addr.municipality || "";
                        const state = addr.state || addr.region || "";
                        const name = city + (state ? `, ${state}` : "");""",
     """                        // Local patch: show the district (kecamatan, e.g. "Mampang Prapatan") instead of
                        // "City, State" — Jakarta has no city field, so it showed the long province name.
                        const name = addr.suburb || addr.city_district || addr.city || addr.town
                            || addr.village || addr.municipality || addr.state || "";"""),
], "weather: geoclue WiFi location, district name")

# ── barM3/BatteryIndicator.qml: pill like the clock's time pill, solid number, level colours ─────
patch(f"{PLUG}/barM3/BatteryIndicator.qml", "Local patch: horizontal pill sized like", [
    ("""    implicitWidth:  !Battery.available ? 0 : vertical ? Appearance.sizes.verticalBarWidth : batteryProgress.valueBarWidth + 8""",
     """    // Local patch: horizontal pill sized like the clock's time pill (52x24, same 5px group padding)
    implicitWidth:  !Battery.available ? 0 : vertical ? Appearance.sizes.verticalBarWidth : batteryProgress.valueBarWidth"""),
    ("""        rotation: root.vertical ? -90 : 0
        highlightColor: (isLow && !isCharging) ? M3Palette.error : M3Palette.pillInk("batteryIndicator")""",
     """        rotation: root.vertical ? -90 : 0
        valueBarWidth: root.vertical ? 30 : 52
        valueBarHeight: root.vertical ? 18 : 24
        font.pixelSize: root.vertical ? 13 : Appearance.font.pixelSize.smallie
        font.weight: root.vertical ? (text.length > 2 ? Font.Medium : Font.DemiBold) : Font.Bold
        // Local patch: theme ink normally; muted amber at <=30%, theme error red at/below battery.low
        highlightColor: root.isLow ? M3Palette.error
            : root.percentage <= 0.3 ? "#d79921" : M3Palette.pillInk("batteryIndicator")"""),
    ("""                id: rowLoader
                active: !root.vertical""",
     """                id: rowLoader
                active: false  // Local patch: no cut-out text, solid overlay below instead"""),
    ("""    BatteryPopup {""",
     """    // Local patch: solid dark number instead of the cut-out, readable over both fill and track
    RowLayout {
        visible: !root.vertical && Battery.available
        anchors.centerIn: batteryProgress
        spacing: 0
        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: -2
            Layout.rightMargin: -1
            fill: 1
            text: "bolt"
            iconSize: Appearance.font.pixelSize.smaller
            color: M3Palette.primaryForeground
            visible: root.isCharging && root.percentage < 1
        }
        StyledText {
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 1
            font: batteryProgress.font
            color: M3Palette.primaryForeground
            text: batteryProgress.text
        }
    }

    BatteryPopup {"""),
], "bar battery pill")

# ── barM3/ClockWidget.qml: time text sat ~1px high in its pill ──────────────────────────────────
patch(f"{PLUG}/barM3/ClockWidget.qml", "Local patch: digits have no descenders", [
    ("""                    id: timeText
                    anchors.centerIn: parent
""", """                    id: timeText
                    anchors.centerIn: parent
                    // Local patch: digits have no descenders, so the line box centres them ~1px high
                    anchors.verticalCenterOffset: 1
"""),
], "clock time centring")

# ── sidebar Bluetooth tile: Bluetooth glyph + reconnect trusted devices on power-on ─────────────
patch(f"{PLUG}/sidebarRight/quickToggles/androidStyle/AndroidBluetoothToggle.qml", "Local patch: always a Bluetooth glyph", [
    ("""    buttonIcon: BluetoothStatus.activeIcon
    mainAction: () => {
        Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter?.enabled
    }
    altAction: () => {
        root.openMenu()
    }""", """    // Local patch: always a Bluetooth glyph (stock showed the connected device's icon, e.g. a keyboard).
    // Clicks stay stock (left = power, right = device list). Turning on also reconnects paired+trusted
    // devices, since the LE keyboard/mouse didn't come back by themselves.
    buttonIcon: !BluetoothStatus.enabled ? "bluetooth_disabled"
        : BluetoothStatus.connected ? "bluetooth_connected" : "bluetooth"
    mainAction: () => {
        const adapter = Bluetooth.defaultAdapter
        if (!adapter) return
        const turnOn = !adapter.enabled
        adapter.enabled = turnOn
        if (turnOn) reconnectTimer.restart()
    }
    altAction: () => {
        root.openMenu()
    }
    Timer {
        id: reconnectTimer
        interval: 1500
        onTriggered: {
            for (const d of Bluetooth.devices.values) {
                if (d.paired && d.trusted && !d.connected) d.connect()
            }
        }
    }"""),
], "bluetooth tile")


def main():
    failed = 0
    for path, marker, edits, note in PATCHES:
        name = os.path.relpath(path, HOME)
        try:
            src = open(path).read()
        except OSError as e:
            print(f"FAILED   {note}: {e}")
            failed += 1
            continue
        if marker in src:
            print(f"ok       {note} (already applied)")
            continue
        out = src
        problem = None
        for old, new in edits:
            if isinstance(old, re.Pattern):
                out, n = old.subn(lambda _m: new, out)
            else:
                n = out.count(old)
                out = out.replace(old, new) if n == 1 else out
            if n != 1:
                problem = f"anchor found {n}x: {(old.pattern if isinstance(old, re.Pattern) else old).strip()[:70]!r}"
                break
        if problem or marker not in out:
            print(f"FAILED   {note} in ~/{name}: {problem or 'marker missing after edit'}")
            failed += 1
            continue
        with open(path, "w") as f:
            f.write(out)
        print(f"patched  {note}")
    if failed:
        print(f"\n{failed} patch(es) failed: upstream changed that code; update the anchors in this script.")
    else:
        print("\nAll patches in place. Run `inir restart` if anything was patched.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
