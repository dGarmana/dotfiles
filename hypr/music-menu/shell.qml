// Material 3 dialog asking which music app to open. Run by hypr/scripts/music-menu.sh as its own
// short-lived Quickshell; the answer is the exit status: 10 = first app, 11 = second, 2 = cancelled.
// Colours come from Lucid's palette (~/.cache/lucid/colours.json), read once per opening.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: win

    readonly property var apps: [
        { name: "YouTube Music", id: "cinhimbnkkaeohfgghhklpknlkffjgod" },
        { name: "Apple Music", id: "blgdilankhbcpipclgpdndahbehalgkh" }
    ]
    property int current: 0
    property bool open: false
    property int answer: 2
    readonly property string font: "Google Sans Flex"

    // Material roles, with the M3 baseline dark scheme if Lucid's file is missing or broken
    readonly property var palette: {
        try { return JSON.parse(file.text()).colors; } catch (e) { return {}; }
    }
    function role(name, fallback) {
        const c = palette[name];
        return c && c.default && /^#[0-9a-f]{6}$/i.test(c.default.color) ? c.default.color : fallback;
    }
    readonly property color cPrimary: role("primary", "#d0bcff")
    readonly property color cOnPrimary: role("on_primary", "#381e72")
    readonly property color cDialog: role("surface_container", "#211f26")
    readonly property color cCard: role("surface_container_highest", "#36343b")
    readonly property color cText: role("on_surface", "#e6e0e9")
    readonly property color cSubtext: role("on_surface_variant", "#cac4d0")

    function finish(code) {
        if (!open) return;
        answer = code;
        open = false;
        leave.start();
    }

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "music-menu"
    Component.onCompleted: open = true

    FileView { id: file; path: Quickshell.env("HOME") + "/.cache/lucid/colours.json"; blockLoading: true; printErrors: false }
    Timer { id: leave; interval: 160; onTriggered: Qt.exit(win.answer) }

    Rectangle {  // scrim; a click outside the dialog cancels
        anchors.fill: parent
        color: "#000000"
        opacity: win.open ? 0.4 : 0
        Behavior on opacity { NumberAnimation { duration: win.open ? 250 : 150 } }
        MouseArea { anchors.fill: parent; onClicked: win.finish(2) }
    }

    Rectangle {
        id: dialog
        anchors.centerIn: parent
        width: row.width + 48
        height: column.height + 48
        radius: 28
        color: win.cDialog
        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : 0.9
        // M3 motion: emphasized decelerate in, quick accelerate out
        Behavior on opacity { NumberAnimation { duration: win.open ? 200 : 120 } }
        Behavior on scale { NumberAnimation { duration: win.open ? 400 : 150; easing.type: Easing.Bezier
            easing.bezierCurve: win.open ? [0.05, 0.7, 0.1, 1, 1, 1] : [0.3, 0, 0.8, 0.15, 1, 1] } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.45; shadowBlur: 1; shadowVerticalOffset: 8 }

        focus: true
        Keys.onPressed: e => {
            const n = win.apps.length;
            if (e.key === Qt.Key_Escape) win.finish(2);
            else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(e.key)) win.finish(10 + win.current);
            else if ([Qt.Key_Left, Qt.Key_Up, Qt.Key_Backtab].includes(e.key)) win.current = (win.current + n - 1) % n;
            else if ([Qt.Key_Right, Qt.Key_Down, Qt.Key_Tab].includes(e.key)) win.current = (win.current + 1) % n;
            else if (e.key === Qt.Key_1 || e.key === Qt.Key_2) win.finish(10 + e.key - Qt.Key_1);
            e.accepted = true;
        }
        MouseArea { anchors.fill: parent }  // clicks on the dialog itself don't cancel

        Column {
            id: column
            anchors.centerIn: parent
            spacing: 20

            Column {
                spacing: 4
                Text { text: "Play music with"; color: win.cText; font { family: win.font; pixelSize: 24 } }
                Text { text: "Only the app you pick will open"; color: win.cSubtext; font { family: win.font; pixelSize: 14 } }
            }

            Row {
                id: row
                spacing: 12
                Repeater {
                    model: win.apps
                    Rectangle {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool selected: win.current === index
                        readonly property color ink: selected ? win.cOnPrimary : win.cText
                        width: 184; height: 168
                        radius: selected ? 36 : 20   // M3 expressive: the selected shape gets rounder
                        color: selected ? win.cPrimary : win.cCard
                        Behavior on radius { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Rectangle {  // state layer
                            anchors.fill: parent
                            radius: parent.radius
                            color: card.ink
                            opacity: mouse.pressed ? 0.12 : mouse.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 100 } }
                        }
                        Column {
                            anchors.centerIn: parent
                            spacing: 16
                            ClippingRectangle {  // Apple's icon is a full square
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 72; height: 72
                                radius: 18
                                color: "transparent"
                                Image {
                                    anchors.fill: parent
                                    sourceSize: Qt.size(144, 144)
                                    source: "file://" + Quickshell.env("HOME") + "/.local/share/icons/hicolor/256x256/apps/chrome-" + card.modelData.id + "-Default.png"
                                }
                                scale: card.selected ? 1.08 : 1
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: card.modelData.name
                                color: card.ink
                                font { family: win.font; pixelSize: 16; weight: Font.Medium }
                            }
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            // moving the pointer selects; a pointer that just happens to sit here doesn't
                            onPositionChanged: win.current = card.index
                            onClicked: win.finish(10 + card.index)
                        }
                    }
                }
            }
        }
    }
}
