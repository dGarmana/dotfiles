// Workspace overview (macOS Mission Control-style) for Hyprland, standalone Quickshell config.
// hyprexpo was dropped from hyprland-plugins in 2026-05, so this replaces it.
// Run:    qs -p ~/.config/hypr/overview -d          (autostart.lua)
// Alt-Tab style: hold Super, tap Tab (Shift+Tab back) to step through windows, release Super to jump there.
//   Super+Tab / Super+Shift+Tab → ipc call overview next / prev   (binds.lua)
// Browse: 4-finger pinch in → ipc call overview toggle. Click a window to focus it, an empty spot to switch
// workspace; Tab / arrows + Enter; Esc or a click outside closes. Input is grabbed with HyprlandFocusGrab
// (like Caelestia's drawers), so keys and clicks never reach the windows underneath. Every MouseArea sets a
// cursorShape: without one the overlay never sets a cursor image and the pointer can stay invisible after closing.
// Colours: Caelestia's current scheme (~/.local/state/caelestia/scheme.json), reloaded on change.
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

ShellRoot {
    id: root

    property bool open: false
    property bool shown: false     // open, or still fading out (keeps thumbnails during the 220 ms fade)
    onOpenChanged: open ? (shown = true) : hideLater.restart()
    Timer { id: hideLater; interval: 260; onTriggered: if (!root.open) root.shown = false }
    property bool holding: false   // opened by Super+Tab: releasing Super commits the selection
    property int selected: 1       // highlighted workspace id
    property string selAddr: ""    // highlighted window address ("" = the workspace itself)

    // ── colours ─────────────────────────────────────────────────────────────
    property var c: ({})
    function col(name, fallback) { return c[name] ? "#" + c[name] : fallback }
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.c = JSON.parse(text()).colours } catch (e) {} }
    }

    // ── data ────────────────────────────────────────────────────────────────
    function workspaceIds(monitorName) {
        const ids = new Set()
        // only workspaces with windows (Hyprland keeps some empty ones alive), plus the current one
        for (const t of Hyprland.toplevels.values) {
            const w = t.lastIpcObject?.workspace
            if (w?.id > 0) ids.add(w.id)   // single monitor here; per-monitor filtering not needed
        }
        const cur = Hyprland.focusedWorkspace?.id
        if (cur > 0) ids.add(cur)
        // one empty workspace after the last, like GNOME / macOS "+"
        const max = ids.size ? Math.max(...ids) : 0
        ids.add(max + 1)
        return [...ids].sort((a, b) => a - b)
    }
    function windowsOn(wsId) {
        return Hyprland.toplevels.values.filter(t => t.lastIpcObject?.workspace?.id === wsId && t.lastIpcObject?.mapped !== false)
    }
    function addrOf(t) { return t.lastIpcObject?.address ?? ("0x" + t.address) }
    // Alt-Tab order: most recently used first (Hyprland's focusHistoryID, 0 = the focused window)
    function allWindows() {
        return Hyprland.toplevels.values.filter(t => (t.lastIpcObject?.workspace?.id ?? 0) > 0)
            .sort((a, b) => (a.lastIpcObject.focusHistoryID ?? 999) - (b.lastIpcObject.focusHistoryID ?? 999))
    }
    readonly property var selWindow: Hyprland.toplevels.values.find(t => addrOf(t) === selAddr) ?? null
    function step(dir, times) {
        const list = allWindows()
        dir = dir * (times || 1)
        if (!list.length) return
        let i = list.findIndex(t => addrOf(t) === selAddr)
        if (i < 0) i = 0
        const t = list[(i + dir + list.length) % list.length]
        selAddr = addrOf(t); selected = t.lastIpcObject.workspace.id
    }
    // Opening refreshes Hyprland's window list asynchronously; the first step must use the fresh focus history,
    // or it reads the order from the previous time. Steps pressed while waiting are queued.
    property int queued: 0
    property bool commitQueued: false   // Super released while waiting for fresh data: commit right after the first step
    Timer { id: fresh; interval: 120; onTriggered: {
        root.step(root.queued > 0 ? 1 : -1, Math.abs(root.queued)); root.queued = 0
        if (root.commitQueued) { root.commitQueued = false; root.commit() }
    } }
    function stepAfterRefresh(dir) {
        if (open && !fresh.running) { step(dir); return }
        if (!open) { show(); holding = true; fresh.restart() }
        queued += dir
    }
    function commit() {
        holding = false
        const t = Hyprland.toplevels.values.find(t => addrOf(t) === selAddr)
        t ? focusWindow(t) : goWorkspace(selected)
    }
    // The HyprlandFocusGrab blocks focus changes while active, so close first and dispatch a moment later.
    property string pending: ""
    Timer { id: later; interval: 60; onTriggered: { Hyprland.dispatch(root.pending); root.pending = "" } }
    function dispatch(cmd) { pending = cmd; later.restart() }
    function goWorkspace(id) { dispatch(`hl.dsp.focus({ workspace = "${id}" })`); open = false; holding = false }
    function focusWindow(t) {
        const addr = t.lastIpcObject?.address ?? ("0x" + t.address)
        dispatch(`hl.dsp.focus({ window = "address:${addr}" })`)
        open = false; holding = false
    }
    function show() {
        Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels(); Hyprland.refreshMonitors()
        selected = Hyprland.focusedWorkspace?.id ?? 1
        selAddr = Hyprland.activeToplevel ? addrOf(Hyprland.activeToplevel) : ""
        open = true
    }

    // Hyprland global shortcuts (binds.lua: hl.dsp.global("overview:next")): reach this process directly,
    // no `qs ipc` process to start, so the overlay has focus before a quick Super tap is released.
    GlobalShortcut { appid: "overview"; name: "next"; onPressed: root.stepAfterRefresh(1) }
    GlobalShortcut { appid: "overview"; name: "prev"; onPressed: root.stepAfterRefresh(-1) }
    GlobalShortcut { appid: "overview"; name: "toggle"; onPressed: root.open ? (root.open = false) : (root.holding = false, root.show()) }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.open ? (root.open = false) : (root.holding = false, root.show()) }
        function next(): void { root.stepAfterRefresh(1) }
        function prev(): void { root.stepAfterRefresh(-1) }
        function open(): void { root.show() }
        function close(): void { root.open = false; root.holding = false }
    }

    // ── UI: one overlay per monitor ──────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: root.shown
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "overview"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            HyprlandFocusGrab {   // all keyboard + pointer input to the overview; a click outside clears it
                windows: [win]
                active: root.open
                onCleared: { root.open = false; root.holding = false }
            }

            readonly property var hmon: Hyprland.monitorFor(modelData)
            readonly property var ids: root.shown ? root.workspaceIds(hmon?.name) : []
            readonly property int cols: Math.min(4, Math.max(2, Math.ceil(Math.sqrt(ids.length))))
            readonly property int rows: Math.max(1, Math.ceil(ids.length / cols))
            readonly property real gap: 24
            readonly property real aspect: modelData.width / modelData.height
            // tile size: fit the grid into 86% of the screen, keeping the monitor's aspect ratio
            readonly property real tileW: Math.min((width * 0.86 - gap * (cols - 1)) / cols,
                                                   ((height * 0.80 - gap * (rows - 1)) / rows) * aspect)
            readonly property real tileH: tileW / aspect

            Rectangle {   // dim + (blurred by the layer rule) backdrop
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha(root.col("scrim", "#000000"), 0.55)
                opacity: root.open ? 1 : 0
                Behavior on opacity { NumberAnimation { id: fade; duration: 220; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.ArrowCursor; onClicked: root.open = false }
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                opacity: backdrop.opacity
                scale: 0.94 + 0.06 * backdrop.opacity
                Connections { target: root; function onOpenChanged() { if (root.open) keys.forceActiveFocus() } }
                Keys.onPressed: e => {
                    const shift = e.modifiers & Qt.ShiftModifier
                    if (e.key === Qt.Key_Escape) { root.open = false; root.holding = false }
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right || e.key === Qt.Key_Down) root.step(1)
                    else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left || e.key === Qt.Key_Up || (e.key === Qt.Key_Tab && shift)) root.step(-1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.commit()
                    else return
                    e.accepted = true
                }
                // hold-Super mode: letting go of Super jumps to the highlighted window
                Keys.onReleased: e => {
                    if (root.holding && (e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R || e.key === Qt.Key_Meta)) {
                        if (fresh.running) root.commitQueued = true; else root.commit()
                        e.accepted = true
                    }
                }

                Rectangle {   // caption: the highlighted window (also covers scrolled-off columns the tile can't show)
                    visible: root.selWindow !== null
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.05 }
                    width: Math.min(parent.width * 0.6, caption.implicitWidth + 40); height: 44; radius: 22
                    color: root.col("surfaceContainerHigh", "#291d19")
                    border.color: root.col("tertiary", "#ffebcb"); border.width: 1
                    Text {
                        id: caption
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.parent.width * 0.6 - 40)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText   // titles come from web pages: never render markup
                        text: root.selWindow ? `${root.selWindow.title || root.selWindow.lastIpcObject?.class || "window"}   ·   workspace ${root.selWindow.lastIpcObject?.workspace?.id ?? "?"}` : ""
                        font { pixelSize: 15; family: "Google Sans Flex" }
                        color: root.col("onSurface", "#f9e0d9")
                    }
                }

                Grid {
                    anchors.centerIn: parent
                    columns: win.cols
                    spacing: win.gap

                    Repeater {
                        model: win.ids
                        delegate: Rectangle {
                            id: tile
                            required property int modelData
                            readonly property int wsId: modelData
                            readonly property bool current: Hyprland.focusedWorkspace?.id === wsId
                            readonly property bool picked: root.selected === wsId
                            readonly property var wins: root.shown ? root.windowsOn(wsId) : []
                            // the monitor's area, like Mission Control: in the scrolling layout, off-screen columns
                            // aren't rendered by Hyprland, so there'd be nothing to capture for them anyway
                            readonly property var box: ({ x: win.hmon?.x ?? 0, y: win.hmon?.y ?? 0,
                                                          w: win.modelData.width, h: win.modelData.height })
                            readonly property real k: Math.min(width / box.w, height / box.h)

                            width: win.tileW; height: win.tileH
                            radius: 14
                            clip: true
                            color: root.col("surfaceContainer", "#221714")
                            border.width: picked || hover.containsMouse ? 3 : current ? 2 : 1
                            border.color: picked || hover.containsMouse ? root.col("primary", "#f9b7a2")
                                        : current ? root.col("secondary", "#e7bdb1") : root.col("outlineVariant", "#55443f")
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            MouseArea {   // empty space → switch to this workspace
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: { root.selected = tile.wsId; root.selAddr = "" }   // movement, not enter: tiles appearing under a resting pointer mustn't steal the Tab choice
                                onClicked: root.goWorkspace(tile.wsId)
                            }

                            Repeater {
                                model: tile.wins
                                delegate: Item {
                                    required property var modelData
                                    readonly property var ipc: modelData.lastIpcObject
                                    x: ((ipc?.at?.[0] ?? 0) - tile.box.x) * tile.k + (tile.width - tile.box.w * tile.k) / 2
                                    y: ((ipc?.at?.[1] ?? 0) - tile.box.y) * tile.k + (tile.height - tile.box.h * tile.k) / 2
                                    width: (ipc?.size?.[0] ?? 0) * tile.k
                                    height: (ipc?.size?.[1] ?? 0) * tile.k

                                    ScreencopyView {
                                        anchors.fill: parent
                                        captureSource: root.shown ? (modelData.wayland ?? null) : null
                                        live: true
                                    }
                                    Rectangle {   // hover outline + fallback label when capture isn't available yet
                                        anchors.fill: parent
                                        radius: 6
                                        color: "transparent"
                                        border.width: winHover.containsMouse || root.selAddr === root.addrOf(modelData) ? 3 : 0
                                        border.color: root.col("tertiary", "#ffebcb")
                                    }
                                    MouseArea {
                                        id: winHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onPositionChanged: { root.selected = tile.wsId; root.selAddr = root.addrOf(modelData) }
                                        onClicked: root.focusWindow(modelData)
                                    }
                                }
                            }

                            Rectangle {   // workspace number chip
                                anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
                                width: label.implicitWidth + 16; height: 26; radius: 13
                                color: tile.current ? root.col("primary", "#f9b7a2") : root.col("surfaceContainerHighest", "#30231e")
                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: tile.wins.length ? tile.wsId : tile.wsId + "  +"
                                    font { pixelSize: 13; weight: Font.DemiBold; family: "Google Sans Flex" }
                                    color: tile.current ? root.col("onPrimary", "#442a21") : root.col("onSurface", "#f9e0d9")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
