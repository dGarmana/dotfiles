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
LOCK = f"{HOME}/.config/quickshell/inir/modules/shared/lock"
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

# ── services/Weather.qml: also keep the US AQI (stock keeps only EAQI unless US units are on) ────
patch(f"{SVC}/Weather.qml", "Local patch: keep US AQI", [
    ("""            aqi: String(Math.round(aqiVal)),
""", """            aqi: String(Math.round(aqiVal)),
            // Local patch: keep US AQI too, for the popup's air card (EAQI saturates above 100 in Jakarta)
            usAqi: (current.us_aqi === undefined || current.us_aqi === null) ? "" : String(Math.round(current.us_aqi)),
"""),
], "weather: keep US AQI")

# ── barM3/WeatherPopup.qml: Pressure card → US AQI card ─────────────────────────────────────────
patch(f"{PLUG}/barM3/WeatherPopup.qml", "Local patch: Pressure card swapped for US AQI", [
    ("""            WeatherCard {
                title: Translation.tr("Pressure")
                symbol: "readiness_score"
                value: Weather.data?.press ?? "720 hpa"
            }""", """            // Local patch: Pressure card swapped for US AQI (number + short US EPA category)
            WeatherCard {
                readonly property real _aqi: parseInt(Weather.airQuality?.usAqi ?? "")
                title: Translation.tr("Air quality")
                symbol: "masks"
                value: isNaN(_aqi) ? "--"
                    : `${_aqi} · ${_aqi <= 50 ? "Good" : _aqi <= 100 ? "Moderate" : _aqi <= 150 ? "Sensitive"
                        : _aqi <= 200 ? "Unhealthy" : _aqi <= 300 ? "Very bad" : "Hazardous"}`
            }"""),
], "weather popup: AQI card")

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


# ── services/Battery.qml: energy, capacity and voltage for the popup's power card ────────────────
patch(f"{SVC}/Battery.qml", "Local patch: the battery popup's power card", [
    ("""    property real timeToFull: !simulating ? UPower.displayDevice.timeToFull : isCharging ? Math.round((1 - percentage) * 7200) : 0
""", """    property real timeToFull: !simulating ? UPower.displayDevice.timeToFull : isCharging ? Math.round((1 - percentage) * 7200) : 0
    // Local patch: the battery popup's power card shows what is actually measured. Energy and capacity come from
    // UPower; UPower gives the shell no voltage, so read the kernel's, again whenever UPower reports a new rate or level.
    readonly property real energy: !simulating ? UPower.displayDevice.energy : percentage * 50
    readonly property real energyFull: !simulating ? UPower.displayDevice.energyCapacity : 50
    property real voltage: simulating ? 12 : 0
    FileView {
        id: voltageFile
        path: "/sys/class/power_supply/BAT0/voltage_now"
        onLoaded: {
            const uv = parseInt(text())
            if (!root.simulating && !isNaN(uv)) root.voltage = uv / 1e6
        }
    }
    onEnergyRateChanged: voltageFile.reload()
    onPercentageChanged: voltageFile.reload()
"""),
], "battery energy / voltage for the popup")

# ── barM3/BatteryPopup.qml: power card with real readings instead of "% of a made-up 60 W" ──────────
patch(f"{PLUG}/barM3/BatteryPopup.qml", "Local patch: power card", [
    ("""            ResourceCard {
                label: Battery.isCharging
                    ? Translation.tr("Charging")
                    : Translation.tr("Draw")
                iconText: "bolt"
                iconShape: MaterialShape.Shape.Pentagon
                value: Math.min(Battery.energyRate / 60, 1.0)
                sublabel: Battery.chargeState == 4
                    ? Translation.tr("Full")
                    : `${Battery.energyRate.toFixed(2)}W`
                sublabelColor: Appearance.colors.colOnSurfaceVariant
                cardWidth: 160
            }
""", """            // Local patch: power card. Upstream showed the rate as a % of a hard-coded 60 W; the charger's real
            // limit isn't readable on this laptop (no UCSI), so show only measured values: rate, time, voltage, energy.
            Rectangle {
                id: powerCard
                // Charging / full in the theme's green (tertiary), on battery in primary, idle on AC in secondary.
                readonly property color accent: Battery.isCharging || Battery.chargeState == 4 ? Appearance.colors.colTertiary
                    : Battery.onBattery ? Appearance.colors.colPrimary
                    : Appearance.colors.colSecondary
                Layout.preferredWidth: 160
                Layout.preferredHeight: 96
                implicitWidth: 160
                implicitHeight: 96
                radius: Appearance.editorialEverywhere ? Appearance.editorial.radius : 16
                color: Qt.tint(Appearance.colors.colSurfaceContainerLow, Qt.rgba(accent.r, accent.g, accent.b, 0.12))
                border.width: 1.5
                border.color: Qt.rgba(accent.r, accent.g, accent.b, 0.45)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: -4
                        spacing: 0

                        MaterialShapeWrappedMaterialSymbol {
                            shape: MaterialShape.Shape.Pentagon
                            text: "bolt"
                            iconSize: Appearance.font.pixelSize.huge
                            implicitSize: 28
                            color: "transparent"
                            colSymbol: powerCard.accent
                            Layout.alignment: Qt.AlignVCenter
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: Battery.energyRate > 0.01 ? `${Battery.energyRate.toFixed(1)} W` : "0 W"
                            font.pixelSize: Appearance.font.pixelSize.large || 18
                            font.weight: Font.Bold
                            font.features: { "tnum": 1 }
                            color: powerCard.accent
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    Item { Layout.fillHeight: true }

                    StyledText {
                        text: Battery.chargeState == 4 ? Translation.tr("Full")
                            : Battery.isCharging ? Translation.tr("Charging")
                            : Battery.onBattery ? Translation.tr("Draw")
                            : Translation.tr("Plugged in")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnSurface
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    StyledText {
                        readonly property bool toFull: Battery.isCharging && Battery.timeToFull > 0
                        readonly property bool toEmpty: Battery.onBattery && Battery.timeToEmpty > 0
                        visible: toFull || toEmpty
                        text: toFull ? Translation.tr("Full in %1").arg(root.formatTime(Battery.timeToFull))
                            : Translation.tr("%1 left").arg(root.formatTime(Battery.timeToEmpty))
                        font.pixelSize: Appearance.font.pixelSize.smallest || 10
                        font.features: { "tnum": 1 }
                        color: Appearance.colors.colOnSurfaceVariant
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: (Battery.voltage > 0 ? `${Battery.voltage.toFixed(2)} V · ` : "")
                            + `${Battery.energy.toFixed(1)} / ${Battery.energyFull.toFixed(1)} Wh`
                        font.pixelSize: Appearance.font.pixelSize.smallest || 10
                        font.features: { "tnum": 1 }
                        color: Appearance.colors.colOnSurfaceVariant
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }
"""),
], "battery popup power card")


# ── kit/ResourceCard.qml: higherIsBetter, so battery health isn't painted as "90 % used" ─────────
patch(f"{PLUG}/kit/ResourceCard.qml", "Local patch: higherIsBetter", [
    ("""    property int cardWidth: 150
""", """    property int cardWidth: 150
    // Local patch: higherIsBetter (battery health): green when high, amber below 80 %, red + border below 60 %.
    // Usage cards (RAM, CPU, swap) keep upstream: red + border above 90 %.
    property bool higherIsBetter: false
    readonly property bool bad: higherIsBetter ? value < 0.6 : value > 0.9
"""),
    ("""    function usageColor(v) {
        if (v > 0.9) return Appearance.colors.colError
""", """    function usageColor(v) {
        if (root.higherIsBetter)
            return v < 0.6 ? Appearance.colors.colError
                : v < 0.8 ? "#d79921"
                : (Appearance.colors.colTertiary || Appearance.m3colors.m3tertiary)
        if (v > 0.9) return Appearance.colors.colError
"""),
    ("""    border.width: root.value > 0.9 ? 1.5 : 0
    border.color: root.value > 0.9 ? Appearance.colors.colError : "transparent"
""", """    border.width: root.bad ? 1.5 : 0
    border.color: root.bad ? Appearance.colors.colError : "transparent"
"""),
], "resource card: higherIsBetter")

# ── barM3/BatteryPopup.qml: Health card counts high as good ──────────────────────────────────────
patch(f"{PLUG}/barM3/BatteryPopup.qml", "Local patch: health is good when high", [
    ("""                value: Battery.health / 100
""", """                value: Battery.health / 100
                higherIsBetter: true // Local patch: health is good when high (needs the ResourceCard patch)
"""),
], "battery popup: health colours")

# ── sidebarLeft/widgets/ContextCard.qml: US AQI in the left sidebar's weather details row ────────
patch(f"{PLUG}/sidebarLeft/widgets/ContextCard.qml", "Local patch: US AQI next to feels-like", [
    ("""                        visible: Weather.data.tempFeelsLike && !Weather.data.tempFeelsLike.startsWith("--")
                    }

                    Item { Layout.fillWidth: true }
""", """                        visible: Weather.data.tempFeelsLike && !Weather.data.tempFeelsLike.startsWith("--")
                    }
                    // Local patch: US AQI next to feels-like (needs the "keep US AQI" Weather.qml patch)
                    WeatherStat {
                        readonly property real _aqi: parseInt(Weather.airQuality?.usAqi ?? "")
                        icon: "masks"
                        value: String(_aqi)
                        tip: Translation.tr("Air quality (US AQI)") + ": " + (_aqi <= 50 ? "Good" : _aqi <= 100 ? "Moderate"
                            : _aqi <= 150 ? "Unhealthy for sensitive groups" : _aqi <= 200 ? "Unhealthy"
                            : _aqi <= 300 ? "Very unhealthy" : "Hazardous")
                        visible: !isNaN(_aqi)
                    }

                    Item { Layout.fillWidth: true }
"""),
], "left sidebar: US AQI stat")

# ── lock/LockContext.qml & Lock.qml: pause fprintd across sleep + exponential backoff ───────────
patch(f"{LOCK}/LockContext.qml", "Local patch: suppress fingerprint PAM across suspend/resume", [
    ("""    function resetClearTimer() {
        passwordClearTimer.restart();
    }

    function reset() {
        root.resetTargetAction();
        root.clearText();
        root.unlockInProgress = false;
        stopFingerPam();
        if (GlobalStates.screenLocked)
            Qt.callLater(root.tryFingerUnlock);
    }""", """    function resetClearTimer() {
        passwordClearTimer.restart();
        if (GlobalStates.screenLocked && !root.sleeping && !fingerPam.active && !fingerprintRetryTimer.running)
            root.rearmFingerUnlock();
    }

    function reset() {
        root.resetTargetAction();
        root.clearText();
        root.unlockInProgress = false;
        root.fingerFailures = 0;
        stopFingerPam();
        if (GlobalStates.screenLocked && !root.sleeping)
            Qt.callLater(root.tryFingerUnlock);
    }"""),
    ("""    function tryFingerUnlock() {
        if (!GlobalStates.screenLocked || !root.fingerprintsConfigured || fingerPam.active)
            return;
        fingerprintRetryTimer.stop();
        if (!fingerPam.start())
            fingerprintRetryTimer.restart();
    }""", """    // Local patch: suppress fingerprint PAM across suspend/resume and back off on repeated errors
    // so a wedged or masked fprintd isn't hammered every 750 ms forever.
    property bool sleeping: false
    property int fingerFailures: 0
    readonly property int maxFingerFailures: 8

    function scheduleFingerRetry() {
        if (!GlobalStates.screenLocked || !root.fingerprintsConfigured || root.sleeping)
            return;
        if (root.fingerFailures >= root.maxFingerFailures)
            return;
        fingerprintRetryTimer.interval = Math.min(12000, 750 * Math.pow(2, root.fingerFailures));
        root.fingerFailures += 1;
        fingerprintRetryTimer.restart();
    }

    function rearmFingerUnlock() {
        root.fingerFailures = 0;
        root.tryFingerUnlock();
    }

    function tryFingerUnlock() {
        if (!GlobalStates.screenLocked || !root.fingerprintsConfigured || root.sleeping || fingerPam.active)
            return;
        fingerprintRetryTimer.stop();
        if (!fingerPam.start())
            root.scheduleFingerRetry();
    }"""),
    ("""        onCompleted: result => {
            if (result == PamResult.Success) {
                fingerprintRetryTimer.stop();
                root.unlocked(root.targetAction);
            } else if (GlobalStates.screenLocked && root.fingerprintsConfigured) {
                // Failed scans, PAM errors and max-tries completions are all
                // recoverable while the lock remains active. Retry through a
                // timer so a broken device/PAM stack cannot create a tight loop.
                fingerprintRetryTimer.restart();
            }
        }""", """        onCompleted: result => {
            if (result == PamResult.Success) {
                fingerprintRetryTimer.stop();
                root.fingerFailures = 0;
                root.unlocked(root.targetAction);
            } else if (GlobalStates.screenLocked && root.fingerprintsConfigured && !root.sleeping) {
                // Failed scans, PAM errors and max-tries completions are all
                // recoverable while the lock remains active. Retry through a
                // timer so a broken device/PAM stack cannot create a tight loop.
                root.scheduleFingerRetry();
            }
        }"""),
], "lock context: fingerprint sleep guard + retry backoff")

# ── lock/LockContext.qml: fingerprint via fprint-verify.py helper + wedged-fprintd recovery ─────
# Quickshell PamContext.abort() kills the PAM child mid-scan, and the Elan MOC driver never finishes
# the cancel, leaving fprintd "already claimed". The helper always VerifyStop+Release on SIGTERM.
# Must come after the "sleep guard + retry backoff" patch above. Root side: install-fprint-fix.sh.
patch(f"{LOCK}/LockContext.qml", "Local patch: verify through fprintd directly", [
    ('    function resetClearTimer() {\n        passwordClearTimer.restart();\n        if (GlobalStates.screenLocked && !root.sleeping && !fingerPam.active && !fingerprintRetryTimer.running)\n            root.rearmFingerUnlock();\n    }\n',
     '    function resetClearTimer() {\n        passwordClearTimer.restart();\n        if (GlobalStates.screenLocked && !root.sleeping && !fingerProc.running && !fingerprintRetryTimer.running)\n            root.rearmFingerUnlock();\n    }\n'),
    ('        root.unlockInProgress = false;\n        root.fingerFailures = 0;\n        stopFingerPam();\n        if (GlobalStates.screenLocked && !root.sleeping)\n            Qt.callLater(root.tryFingerUnlock);\n',
     '        root.unlockInProgress = false;\n        root.fingerFailures = 0;\n        // Local patch: keep a running fingerprint scan alive; only start one if none is running.\n        if (GlobalStates.screenLocked && !root.sleeping)\n            Qt.callLater(root.tryFingerUnlock);\n'),
    ('\n    function tryFingerUnlock() {\n        if (!GlobalStates.screenLocked || !root.fingerprintsConfigured || root.sleeping || fingerPam.active)\n            return;\n        fingerprintRetryTimer.stop();\n        if (!fingerPam.start())\n            root.scheduleFingerRetry();\n    }\n\n    function stopFingerPam() {\n        fingerprintRetryTimer.stop();\n        if (fingerPam.active)\n            fingerPam.abort();\n    }\n\n',
     '\n    function tryFingerUnlock() {\n        if (!GlobalStates.screenLocked || !root.fingerprintsConfigured || root.sleeping || fingerProc.running || fingerRecoverProc.running)\n            return;\n        fingerprintRetryTimer.stop();\n        root.fingerStartedAt = Date.now();\n        fingerProc.running = true;\n    }\n\n    // Local patch: recover a wedged fprintd. If the sensor is left "already claimed"\n    // (e.g. by a client killed mid-scan), start fprintd-recover.service (USB reset +\n    // fprintd restart; a polkit rule lets this user start only that unit).\n    property real fingerStartedAt: 0\n    property int fingerQuickFails: 0\n    property real lastFingerRecover: 0\n\n    function recoverFingerprint() {\n        if (fingerRecoverProc.running || Date.now() - root.lastFingerRecover < 30000)\n            return false;\n        console.warn("[LockContext] fingerprint sensor wedged, recovering fprintd");\n        root.lastFingerRecover = Date.now();\n        fingerRecoverProc.running = true;\n        return true;\n    }\n\n    Process {\n        id: fingerRecoverProc\n        command: ["systemctl", "start", "--no-ask-password", "fprintd-recover.service"]\n        onExited: (exitCode, exitStatus) => {\n            root.fingerQuickFails = 0;\n            root.fingerFailures = 0;\n            if (exitCode !== 0)\n                console.warn("[LockContext] fprintd-recover.service failed: " + exitCode);\n            fingerprintRetryTimer.interval = 1000;\n            fingerprintRetryTimer.restart();\n        }\n    }\n\n    function stopFingerPam() {\n        fingerprintRetryTimer.stop();\n        // SIGTERM lets the helper VerifyStop + Release; killing a PAM child mid-scan wedged fprintd.\n        if (fingerProc.running)\n            fingerProc.signal(15);\n    }\n\n'),
    ('    }\n\n    PamContext {\n        id: fingerPam\n\n        configDirectory: "pam"\n        config: "fprintd.conf"\n\n        onCompleted: result => {\n            if (result == PamResult.Success) {\n                fingerprintRetryTimer.stop();\n                root.fingerFailures = 0;\n                root.unlocked(root.targetAction);\n            } else if (GlobalStates.screenLocked && root.fingerprintsConfigured && !root.sleeping) {\n                // Failed scans, PAM errors and max-tries completions are all\n                // recoverable while the lock remains active. Retry through a\n                // timer so a broken device/PAM stack cannot create a tight loop.\n                root.scheduleFingerRetry();\n            }\n        }\n    }\n',
     '    }\n\n    // Local patch: verify through fprintd directly (helper always stops the scan cleanly).\n    // Exit codes: 0 match, 1 stopped, 2 device error, 3 sensor already claimed, 4 no device.\n    Process {\n        id: fingerProc\n        command: ["/usr/bin/python3", "-I", Quickshell.env("HOME") + "/.config/inir-patches/fprint-verify.py"]\n        onExited: (exitCode, exitStatus) => {\n            if (exitCode === 0) {\n                fingerprintRetryTimer.stop();\n                root.fingerFailures = 0;\n                root.fingerQuickFails = 0;\n                if (GlobalStates.screenLocked)\n                    root.unlocked(root.targetAction);\n                return;\n            }\n            if (exitCode === 1 || !GlobalStates.screenLocked || !root.fingerprintsConfigured || root.sleeping)\n                return;\n            console.warn("[LockContext] fingerprint helper exited " + exitCode);\n            if (exitCode === 3 && root.recoverFingerprint())\n                return;\n            // Device errors that end within a few seconds, repeatedly, also mean a wedged fprintd.\n            root.fingerQuickFails = (Date.now() - root.fingerStartedAt < 10000) ? root.fingerQuickFails + 1 : 0;\n            if (root.fingerQuickFails >= 3 && exitCode === 2 && root.recoverFingerprint())\n                return;\n            root.scheduleFingerRetry();\n        }\n    }\n'),
], "lock context: fprintd helper + wedged-fprintd recovery")

patch(f"{LOCK}/Lock.qml", "Local patch: stop fingerprint PAM before locking for sleep", [
    ("""            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) {
                    SystemInfo.refreshIdentity();
                    lockContext.reset();
                    lockContext.tryFingerUnlock();
                }
            }""", """            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) {
                    SystemInfo.refreshIdentity();
                    lockContext.reset();
                } else {
                    lockContext.sleeping = false;
                    lockContext.stopFingerPam();
                }
            }"""),
    ("""            lockActivateDelay.stop();
            if (!GlobalStates.screenLocked)
                GlobalStates.screenLocked = true;
            return lock.secure ? "secure" : "locking";""", """            // Local patch: stop fingerprint PAM before locking for sleep so fprintd isn't mid-scan during s2idle
            lockContext.sleeping = true;
            lockContext.stopFingerPam();
            lockActivateDelay.stop();
            if (!GlobalStates.screenLocked)
                GlobalStates.screenLocked = true;
            return lock.secure ? "secure" : "locking";"""),
    ("""        function focus(): void {
            // swayidle calls this after logind resumes. Besides restoring lock
            // focus, broadcast the lifecycle event so persistent layer-shell
            // hosts can renegotiate native focus/input state.
            Idle.notifyResumed();
            lockContext.shouldReFocus();
        }""", """        function focus(): void {
            // swayidle calls this after logind resumes. Besides restoring lock
            // focus, broadcast the lifecycle event so persistent layer-shell
            // hosts can renegotiate native focus/input state.
            Idle.notifyResumed();
            lockContext.sleeping = false;
            lockContext.rearmFingerUnlock();
            lockContext.shouldReFocus();
        }"""),
], "lock: stop fingerprint before sleep, rearm on resume")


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
