// Keyboard shortcut cheat sheet (Super+/), part of the overview's Quickshell instance (shell.qml).
// Reads the live binds from `hyprctl binds -j` every time it opens, so it never goes stale: every bind with a
// `description = "Group: Action"` in hypr/config/binds.lua shows up, binds sharing a description are merged
// (Super+1 … Super+0 → "Super + 1…0"). Touchpad gestures can't be listed by Hyprland, so they're written here
// (keep in sync with hypr/config/inputs.lua). Esc, Super+/ again or a click closes it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: sheet
    required property var theme          // shell.qml root: col(name, fallback)
    property bool open: false
    // While open, Hyprland is in the "cheatsheet" submap (binds.lua: only Esc and Super+/), so Super+Q etc. pressed
    // while reading can't act on the window behind it.
    onOpenChanged: Hyprland.dispatch(open ? 'hl.dsp.submap("cheatsheet")' : 'hl.dsp.submap("reset")')
    property var groups: []              // [{ name, items: [{ keys, action }] }]

    readonly property var order: ["Windows", "Workspaces", "Monitors", "Apps", "Shell", "Tools", "Screen", "Hardware", "Gestures"]
    readonly property var gestures: [
        { keys: "3 fingers ← →", action: "Scroll columns" },
        { keys: "3 fingers ↑ ↓", action: "Switch workspace" },
        { keys: "3-finger pinch", action: "Zoom the screen" },
        { keys: "4 fingers ↑", action: "Dashboard" },
        { keys: "4 fingers ↓", action: "Launcher" },
        { keys: "4 fingers →", action: "Fullscreen" },
        { keys: "4 fingers ←", action: "Float / tile" },
        { keys: "4-finger pinch in", action: "Workspace overview" },
    ]

    function toggle() { open ? (open = false) : show() }
    function show() { reader.running = true }

    // ── key names ────────────────────────────────────────────────────────────
    function mods(mask) {
        const out = []
        if (mask & 64) out.push("Super")
        if (mask & 4) out.push("Ctrl")
        if (mask & 8) out.push("Alt")
        if (mask & 1) out.push("Shift")
        return out
    }
    readonly property var names: ({
        "Return": "Enter", "grave": "`", "Escape": "Esc", "mouse_up": "Scroll ↑", "mouse_down": "Scroll ↓",
        "mouse:272": "Left drag", "mouse:273": "Right drag", "Left": "←", "Right": "→", "Up": "↑", "Down": "↓",
        "Minus": "−", "Plus": "+", "code:82": "Keypad −", "code:86": "Keypad +", "Print": "PrtSc", "Space": "Space",
        "XF86AudioRaiseVolume": "Vol +", "XF86AudioLowerVolume": "Vol −", "XF86AudioMute": "Mute",
        "XF86AudioMicMute": "Mic mute", "XF86AudioPlay": "Play", "XF86AudioPause": "Pause", "XF86AudioNext": "Next",
        "XF86AudioPrev": "Prev", "XF86MonBrightnessUp": "Bright +", "XF86MonBrightnessDown": "Bright −",
        "XF86Calculator": "Calc key", "Tab": "Tab", "slash": "/"
    })
    function keyName(b) {
        let k = b.key || ("code:" + b.keycode)   // keycode binds (keypad, digits) come with an empty key name
        if (b.keycode >= 10 && b.keycode <= 19) k = String((b.keycode - 9) % 10)
        const m = /^code:(\d+)$/.exec(k)
        if (m && +m[1] >= 10 && +m[1] <= 19) k = String((+m[1] - 9) % 10)
        return names[k] ?? (k.length === 1 ? k.toUpperCase() : k)
    }
    function digitOrder(d) { return d === "0" ? 10 : +d }

    function build(json) {
        const byDesc = {}
        for (const b of JSON.parse(json)) {
            if (!b.has_description || b.submap !== "") continue
            const i = b.description.indexOf(":")
            const group = i > 0 ? b.description.slice(0, i).trim() : "Other"
            const action = i > 0 ? b.description.slice(i + 1).trim() : b.description
            const id = group + "\n" + action
            const prefix = mods(b.modmask).join(" + ")
            if (!byDesc[id]) byDesc[id] = { group, action, combos: {} }
            if (!byDesc[id].combos[prefix]) byDesc[id].combos[prefix] = []
            byDesc[id].combos[prefix].push(keyName(b))
        }
        const groups = {}
        for (const e of Object.values(byDesc)) {
            // one line per modifier set; a run of digits becomes "1…0"
            const keys = Object.entries(e.combos).map(([prefix, ks]) => {
                ks = [...new Set(ks)]
                let tail
                if (ks.length > 2 && ks.every(k => /^\d$/.test(k))) {
                    ks.sort((a, b) => digitOrder(a) - digitOrder(b))
                    tail = ks[0] + "…" + ks[ks.length - 1]
                } else tail = ks.join(" / ")
                return prefix ? prefix + " + " + tail : tail
            }).join("   or   ")
            if (!groups[e.group]) groups[e.group] = []
            groups[e.group].push({ keys, action: e.action })
        }
        groups["Gestures"] = gestures
        const names = Object.keys(groups).sort((a, b) => {
            const ia = order.indexOf(a), ib = order.indexOf(b)
            return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib)
        })
        // masonry: each group goes to the currently shortest of three columns (by line count)
        const cols = [[], [], []], h = [0, 0, 0]
        for (const n of names) {
            const i = h.indexOf(Math.min(...h))
            cols[i].push({ name: n, items: groups[n] })
            h[i] += groups[n].length + 3
        }
        sheet.groups = cols
    }

    Process {
        id: reader
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { try { sheet.build(text) } catch (e) { console.warn("cheatsheet:", e) } sheet.open = true }
        }
    }

    // ── UI (focused monitor only) ────────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool here: Hyprland.monitorFor(modelData)?.name === Hyprland.focusedMonitor?.name
            visible: sheet.open && here
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "overview"     // same blur layer rule as the overview
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: sheet.open = false }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(sheet.theme.col("surface", "#1a110f"), 0.72)
                focus: true
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape || e.key === Qt.Key_Slash || e.key === Qt.Key_Question) { sheet.open = false; e.accepted = true }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.ArrowCursor; onClicked: sheet.open = false }

                Text {
                    id: title
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 36 }
                    text: "Keyboard shortcuts"
                    font { pixelSize: 26; weight: Font.DemiBold; family: "Google Sans Flex" }
                    color: sheet.theme.col("onSurface", "#f1dfda")
                }
                Text {
                    anchors { top: title.bottom; horizontalCenter: parent.horizontalCenter; topMargin: 4 }
                    text: "Esc to close  ·  from hypr/config/binds.lua"
                    font { pixelSize: 13; family: "Google Sans Flex" }
                    color: sheet.theme.col("onSurfaceVariant", "#d8c2bc")
                }

                Flickable {
                    anchors { fill: parent; topMargin: 104; bottomMargin: 24; leftMargin: 40; rightMargin: 40 }
                    contentHeight: flow.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    MouseArea {   // clicks on the gaps between cards close it too (the Flickable eats them otherwise)
                        width: parent.width; height: Math.max(parent.height, flow.implicitHeight)
                        cursorShape: Qt.ArrowCursor
                        onClicked: sheet.open = false
                    }

                    Row {
                        id: flow
                        width: parent.width
                        spacing: 16
                        Repeater {
                          model: sheet.groups   // three columns
                          Column {
                            required property var modelData
                            width: (flow.width - 2 * flow.spacing) / 3
                            spacing: 16
                            Repeater {
                            model: parent.modelData
                            Rectangle {   // one card per group
                                required property var modelData
                                width: parent.width
                                height: col.implicitHeight + 28
                                radius: 18
                                color: sheet.theme.col("surfaceContainer", "#271d1b")
                                border.width: 1
                                border.color: sheet.theme.col("outlineVariant", "#53433f")
                                Column {
                                    id: col
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                    spacing: 6
                                    Text {
                                        text: modelData.name
                                        font { pixelSize: 15; weight: Font.DemiBold; family: "Google Sans Flex" }
                                        color: sheet.theme.col("primary", "#ffb5a0")
                                        bottomPadding: 2
                                    }
                                    Repeater {
                                        model: modelData.items
                                        Row {
                                            required property var modelData
                                            spacing: 10
                                            width: col.width
                                            Rectangle {   // key chip
                                                width: Math.min(keyText.implicitWidth + 14, col.width * 0.58)
                                                height: 22; radius: 7
                                                color: sheet.theme.col("surfaceContainerHighest", "#3d3230")
                                                Text {
                                                    id: keyText
                                                    anchors.centerIn: parent
                                                    width: Math.min(implicitWidth, col.width * 0.58 - 14)
                                                    elide: Text.ElideRight
                                                    text: modelData.keys
                                                    textFormat: Text.PlainText
                                                    font { pixelSize: 11; family: "JetBrainsMono Nerd Font" }
                                                    color: sheet.theme.col("onSurface", "#f1dfda")
                                                }
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: col.width * 0.42 - 10
                                                elide: Text.ElideRight
                                                text: modelData.action
                                                textFormat: Text.PlainText
                                                font { pixelSize: 13; family: "Google Sans Flex" }
                                                color: sheet.theme.col("onSurfaceVariant", "#d8c2bc")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                          }
                          }
                    }
                }
            }
        }
    }
}
