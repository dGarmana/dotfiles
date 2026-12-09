// Workspace overview (macOS Mission Control-style) for Hyprland, standalone Quickshell config.
// hyprexpo was dropped from hyprland-plugins in 2026-05, so this replaces it.
// Run:    qs -p ~/.config/hypr/overview -d          (autostart.lua)
// Super+Tab: hold Super, tap Tab (Shift+Tab back) or arrows to move between WORKSPACES, release Super to go there.
// Browse: 4-finger pinch. Click a window to focus it, a tile to switch workspace; Esc or a click outside closes.
// While open, Hyprland is in the "overview" submap (binds.lua), so Tab/arrows (with or without Super) only drive
// the overview and no normal shortcut (Super+arrows moving windows…) fires behind it; Esc there also resets the
// submap in Hyprland itself, so a crashed overview can never trap the keyboard. Input: HyprlandFocusGrab. Every MouseArea sets a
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
    onOpenChanged: {
        open ? (shown = true) : hideLater.restart()
        // submap: only overview keys active while open (binds.lua), normal shortcuts back when closed
        Hyprland.dispatch(open ? 'hl.dsp.submap("overview")' : 'hl.dsp.submap("reset")')
    }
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
    // The overview opens on the focused monitor only and lists that monitor's workspaces, so thumbnails
    // are always positioned against the monitor they belong to.
    property string monitor: ""
    // Pinned workspaces (COSMIC-style): always shown, even when empty, with a label. Keep them persistent in Hyprland
    // (workspace rule in config/misc.lua) so the id stays reserved.
    readonly property var pins: ({ 10: "Showcase" })
    function monitorOf(wsId) { return Hyprland.workspaces.values.find(w => w.id === wsId)?.monitor?.name ?? "" }
    function workspaceIds() {
        const ids = new Set()
        // only workspaces with windows (Hyprland keeps some empty ones alive), plus the current one
        for (const t of Hyprland.toplevels.values) {
            const w = t.lastIpcObject?.workspace
            if (w?.id > 0 && monitorOf(w.id) === monitor) ids.add(w.id)
        }
        const cur = Hyprland.focusedWorkspace?.id
        if (cur > 0) ids.add(cur)
        // "+" (like GNOME / macOS): the first id after the occupied/current ones that is free to use. Pinned ids
        // don't count, so the Showcase 10 (empty or not) doesn't push it to 11. Skipped: pinned ids, ids with windows, and ids
        // living on another monitor (empty persistent ones here, like 2 and 3, are fine to reuse).
        const taken = id => pins[id] !== undefined || windowsOn(id).length > 0
                            || (monitorOf(id) !== "" && monitorOf(id) !== monitor)
        const unpinned = [...ids].filter(id => pins[id] === undefined)   // pins never set where "+" starts
        let next = (unpinned.length ? Math.max(...unpinned) : 0) + 1
        while (taken(next)) next++
        for (const id in pins) if (monitorOf(+id) === monitor || monitorOf(+id) === "") ids.add(+id)
        return [...[...ids].sort((a, b) => a - b), next]   // "+" always last
    }
    function windowsOn(wsId) {
        return Hyprland.toplevels.values.filter(t => t.lastIpcObject?.workspace?.id === wsId && t.lastIpcObject?.mapped !== false)
    }
    function addrOf(t) { return t.lastIpcObject?.address ?? ("0x" + t.address) }
    readonly property var selWindow: Hyprland.toplevels.values.find(t => addrOf(t) === selAddr) ?? null
    property int gridCols: 2                 // set by the overlay (single monitor)
    // Hover selects only when the pointer really moves on screen: the zoom-in animation moves tiles under a
    // resting pointer, which Qt also reports as movement and would steal the keyboard choice.
    property point lastPointer: Qt.point(-1, -1)
    function pointerMoved(item, mouse) {
        const p = item.mapToItem(null, mouse.x, mouse.y)
        const moved = lastPointer.x >= 0 && (Math.abs(p.x - lastPointer.x) + Math.abs(p.y - lastPointer.y)) > 3
        lastPointer = p
        return moved
    }
    // move the workspace selection: ±1 = previous/next tile, ±gridCols = row up/down (no wrap for rows)
    function step(dir, wrap) {
        const ids = workspaceIds()
        if (!ids.length) return
        let i = ids.indexOf(selected); if (i < 0) i = 0
        let j = i + dir
        // queued presses can add up past the list in either direction: normalise negatives too
        j = wrap ? ((j % ids.length) + ids.length) % ids.length : Math.max(0, Math.min(ids.length - 1, j))
        selected = ids[j]; selAddr = ""
    }
    // Opening refreshes Hyprland's lists asynchronously; queue steps (and a Super release) until the data is fresh.
    property int queued: 0
    property bool commitQueued: false
    Timer { id: fresh; interval: 120; onTriggered: {
        if (root.queued !== 0) root.step(root.queued, true); root.queued = 0   // +1 −1 cancels out
        if (root.commitQueued) { root.commitQueued = false; root.commit() }
    } }
    function move(dir, wrap) {
        if (open && !fresh.running) { step(dir, wrap); return }
        if (!open) { show(); holding = true; fresh.restart() }
        queued += dir
    }
    function commit() {
        if (fresh.running) { commitQueued = true; return }
        const t = selWindow
        t ? focusWindow(t) : goWorkspace(selected)
    }
    function close() { open = false; holding = false; fresh.stop(); queued = 0; commitQueued = false }
    // The HyprlandFocusGrab blocks focus changes while active, so close first and dispatch a moment later.
    property string pending: ""
    Timer { id: later; interval: 60; onTriggered: { Hyprland.dispatch(root.pending); root.pending = "" } }
    function dispatch(cmd) { pending = cmd; later.restart() }
    function goWorkspace(id) { dispatch(`hl.dsp.focus({ workspace = "${id}" })`); close() }
    function focusWindow(t) { dispatch(`hl.dsp.focus({ window = "address:${addrOf(t)}" })`); close() }
    function show() {
        Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels(); Hyprland.refreshMonitors()
        monitor = Hyprland.focusedMonitor?.name ?? ""
        selected = Hyprland.focusedWorkspace?.id ?? 1
        selAddr = ""
        lastPointer = Qt.point(-1, -1)
        open = true
    }

    // Hyprland global shortcuts (binds.lua): reach this process directly (no process start), so a quick tap isn't missed
    GlobalShortcut { appid: "overview"; name: "next";   onPressed: root.move(1, true) }
    GlobalShortcut { appid: "overview"; name: "prev";   onPressed: root.move(-1, true) }
    GlobalShortcut { appid: "overview"; name: "left";   onPressed: root.move(-1, false) }
    GlobalShortcut { appid: "overview"; name: "right";  onPressed: root.move(1, false) }
    GlobalShortcut { appid: "overview"; name: "up";     onPressed: root.move(-root.gridCols, false) }
    GlobalShortcut { appid: "overview"; name: "down";   onPressed: root.move(root.gridCols, false) }
    GlobalShortcut { appid: "overview"; name: "commit"; onPressed: root.commit() }
    GlobalShortcut { appid: "overview"; name: "close";  onPressed: root.close() }
    GlobalShortcut { appid: "overview"; name: "release"; onReleased: if (root.open && root.holding) root.commit() }
    // Keyboard shortcut cheat sheet (CheatSheet.qml), Super+/
    CheatSheet { id: cheat; theme: root }
    GlobalShortcut { appid: "overview"; name: "cheatsheet"; onPressed: { root.close(); cheat.toggle() } }
    GlobalShortcut { appid: "overview"; name: "toggle"; onPressed: root.open ? root.close() : (root.holding = false, root.show()) }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.open ? root.close() : (root.holding = false, root.show()) }
        function next(): void { root.move(1, true) }
        function prev(): void { root.move(-1, true) }
        function open(): void { root.show() }
        function close(): void { root.close() }
    }

    // ── UI: one overlay per monitor ──────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: root.shown && hmon?.name === root.monitor
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "overview"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            HyprlandFocusGrab {   // all keyboard + pointer input to the overview; a click outside clears it
                windows: [win]
                active: root.open && win.visible
                onCleared: root.close()
            }

            readonly property var hmon: Hyprland.monitorFor(modelData)
            readonly property var ids: root.shown ? root.workspaceIds() : []
            readonly property int cols: Math.min(4, Math.max(2, Math.ceil(Math.sqrt(ids.length))))
            readonly property int rows: Math.max(1, Math.ceil(ids.length / cols))
            readonly property real gap: 24
            readonly property real aspect: modelData.width / modelData.height
            // tile size: fit the grid into 86% of the screen, keeping the monitor's aspect ratio
            readonly property real tileW: Math.min((width * 0.86 - gap * (cols - 1)) / cols,
                                                   ((height * 0.80 - gap * (rows - 1)) / rows) * aspect)
            readonly property real tileH: tileW / aspect
            onColsChanged: root.gridCols = cols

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
                    // normally the submap binds handle these; kept for when they reach the overlay directly
                    if (e.key === Qt.Key_Escape) root.close()
                    else if (e.key === Qt.Key_Backtab || (e.key === Qt.Key_Tab && shift)) root.move(-1, true)
                    else if (e.key === Qt.Key_Tab) root.move(1, true)
                    else if (e.key === Qt.Key_Left) root.move(-1, false)
                    else if (e.key === Qt.Key_Right) root.move(1, false)
                    else if (e.key === Qt.Key_Up) root.move(-root.gridCols, false)
                    else if (e.key === Qt.Key_Down) root.move(root.gridCols, false)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.commit()
                    else return
                    e.accepted = true
                }
                // hold-Super mode: letting go of Super jumps to the highlighted window
                Keys.onReleased: e => {
                    if (root.holding && (e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R || e.key === Qt.Key_Meta)) {
                        root.commit()
                        e.accepted = true
                    }
                }

                Rectangle {   // caption: the highlighted window (also covers scrolled-off columns the tile can't show)
                    visible: root.open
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
                        text: root.selWindow ? `${root.selWindow.title || root.selWindow.lastIpcObject?.class || "window"}   ·   workspace ${root.selected}`
                            : root.windowsOn(root.selected).length === 0 && Hyprland.focusedWorkspace?.id !== root.selected && root.pins[root.selected] === undefined ? "New workspace"
                            : `${root.pins[root.selected] ?? "Workspace " + root.selected}  ·  ${root.windowsOn(root.selected).length || "empty"}${root.windowsOn(root.selected).length ? " window" + (root.windowsOn(root.selected).length > 1 ? "s" : "") : ""}`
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
                            readonly property bool pinned: root.pins[wsId] !== undefined
                            readonly property bool isNew: !wins.length && !current && !pinned   // the "+" tile after the last workspace
                            // the monitor's area, like Mission Control: in the scrolling layout, off-screen columns
                            // aren't rendered by Hyprland, so there'd be nothing to capture for them anyway
                            readonly property var box: ({ x: win.hmon?.x ?? 0, y: win.hmon?.y ?? 0,
                                                          w: win.modelData.width, h: win.modelData.height })
                            readonly property real k: Math.min(width / box.w, height / box.h)

                            width: win.tileW; height: win.tileH
                            radius: 14
                            clip: true
                            color: isNew ? "transparent" : root.col("surfaceContainer", "#221714")
                            border.width: picked || hover.containsMouse ? 3 : current ? 2 : 1
                            border.color: picked || hover.containsMouse ? root.col("primary", "#f9b7a2")
                                        : current ? root.col("secondary", "#e7bdb1") : root.col("outlineVariant", "#55443f")
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            MouseArea {   // empty space → switch to this workspace
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: mouse => { if (root.pointerMoved(hover, mouse)) { root.selected = tile.wsId; root.selAddr = "" } }   // movement, not enter: tiles appearing under a resting pointer mustn't steal the Tab choice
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
                                        onPositionChanged: mouse => { if (root.pointerMoved(winHover, mouse)) { root.selected = tile.wsId; root.selAddr = root.addrOf(modelData) } }
                                        onClicked: root.focusWindow(modelData)
                                    }
                                }
                            }

                            Text {   // big "+" so the new-workspace tile doesn't look like another workspace
                                visible: tile.isNew
                                anchors.centerIn: parent
                                text: "+"
                                font { pixelSize: Math.min(tile.width, tile.height) * 0.45; weight: Font.Light; family: "Google Sans Flex" }
                                color: tile.picked || hover.containsMouse ? root.col("primary", "#f9b7a2") : root.col("outline", "#a08c86")
                            }

                            Rectangle {   // workspace number chip
                                visible: !tile.isNew
                                anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
                                width: label.implicitWidth + 16; height: 26; radius: 13
                                color: tile.current ? root.col("primary", "#f9b7a2") : root.col("surfaceContainerHighest", "#30231e")
                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: tile.pinned ? `${tile.wsId}  ·  ${root.pins[tile.wsId]}` : tile.wsId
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
