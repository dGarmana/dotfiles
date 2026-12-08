import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    readonly property bool hasUnknownLength: (Players.active?.length ?? 0) > 2147483647

    function lengthStr(length: int): string {
        if (length < 0)
            return "-1:-1";

        const hours = Math.floor(length / 3600);
        const mins = Math.floor((length % 3600) / 60);
        const secs = Math.floor(length % 60).toString().padStart(2, "0");

        if (hours > 0)
            return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
        return `${mins}:${secs}`;
    }

    spacing: Tokens.spacing.extraSmall

    Timer {
        running: Players.active?.isPlaying ?? false
        interval: GlobalConfig.dashboard.mediaUpdateInterval
        triggeredOnStart: true
        repeat: true
        onTriggered: Players.active?.positionChanged()
    }

    StyledText {
        Layout.fillWidth: true
        text: Players.active?.trackTitle ?? ""
        font: Tokens.font.title.large
        elide: Text.ElideRight
        animate: true
    }

    StyledText {
        Layout.fillWidth: true
        text: Players.active?.trackArtist || Tr.tr("Unknown artist")
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.title.medium
        elide: Text.ElideRight
        animate: true
    }

    StyledText {
        Layout.fillWidth: true
        text: Players.active?.trackAlbum || Tr.tr("Unknown album")
        color: Colours.palette.m3secondary
        font: Tokens.font.title.medium
        elide: Text.ElideRight
        animate: true
    }

    // ── Audio path info (source → output, bit-perfect check) ──
    property var audioInfo: ({})

    function fmtShort(f: string): string {
        if (!f) return "?";
        const m = f.match(/^([FSU])(\d+)/);
        return m ? (m[1] === "F" ? `${m[2]}f` : `${m[2]}-bit`) : f;
    }
    function khz(r: int): string {
        return r ? `${(r / 1000).toFixed(r % 1000 ? 1 : 0)} kHz` : "?";
    }
    function chans(c: int): string {
        return c === 1 ? "Mono" : c === 2 ? "Stereo" : c ? `${c}ch` : "";
    }

    Process {
        id: audioProc
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/audioinfo.py",
            Players.active?.identity ?? "", String(Players.active?.metadata?.["xesam:url"] ?? "")]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.audioInfo = JSON.parse(text); } catch (e) { root.audioInfo = {}; }
            }
        }
    }

    Timer {
        running: root.visible && (Players.active?.isPlaying ?? false)
        interval: 3000
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!audioProc.running) audioProc.running = true
    }

    // Short chips that wrap onto new lines instead of being cut off
    readonly property var audioChips: {
        const i = root.audioInfo, f = i.file, s = i.src, o = i.sink, out = [];
        if (f) {
            if (f.codec) out.push({ t: f.codec.toUpperCase(), c: 1 });
            if (f.bits) out.push({ t: `${f.bits}-bit`, c: 1 });
            if (f.kbps) out.push({ t: `${f.kbps} kb/s`, c: 1 });
        }
        if (s) {
            out.push({ t: root.khz(f?.rate ?? s.rate) });
            if (o) out.push({ t: `${root.fmtShort(s.format)} → ${root.fmtShort(o.format)}` });
            if (root.chans(s.channels)) out.push({ t: root.chans(s.channels) });
        }
        if (o) {
            const src = f?.rate ?? s?.rate ?? 0;
            out.push(src && src !== o.rate
                ? { t: `⚠ ${root.khz(src)} → ${root.khz(o.rate)}`, c: 2 }
                : { t: "✓ Native rate", c: 3 });
            if (i.latencyMs) out.push({ t: `${Math.round(i.latencyMs)} ms` });
        }
        return out;
    }

    Flow {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        visible: root.audioChips.length > 0
        spacing: 3

        Repeater {
            model: root.audioChips

            Rectangle {
                required property var modelData
                implicitWidth: chipText.implicitWidth + 10
                implicitHeight: chipText.implicitHeight + 2
                radius: height / 2
                color: modelData.c === 2 ? Colours.palette.m3errorContainer
                     : modelData.c === 3 ? Colours.palette.m3primaryContainer
                     : modelData.c === 1 ? Colours.palette.m3tertiaryContainer
                     : Colours.palette.m3surfaceContainerHigh

                StyledText {
                    id: chipText
                    anchors.centerIn: parent
                    text: parent.modelData.t
                    font.family: Tokens.font.label.small.family
                    font.pointSize: Tokens.font.label.small.pointSize * 0.85
                    color: parent.modelData.c === 2 ? Colours.palette.m3onErrorContainer
                         : parent.modelData.c === 3 ? Colours.palette.m3onPrimaryContainer
                         : parent.modelData.c === 1 ? Colours.palette.m3onTertiaryContainer
                         : Colours.palette.m3onSurfaceVariant
                }
            }
        }
    }

    RowLayout {
        Layout.topMargin: Tokens.spacing.small
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        TextMetrics {
            id: timeMetrics

            text: Players.active ? root.lengthStr(Math.max(Players.active.position, root.hasUnknownLength ? 0 : Players.active.length)).replace(/[1-9]/g, "0") : "00:00"
            font: Tokens.font.label.medium
        }

        StyledText {
            id: positionLabel

            Layout.preferredWidth: timeMetrics.width
            text: root.lengthStr(Players.active?.position ?? -1)
            color: Colours.palette.m3onSurfaceVariant
            font: timeMetrics.font
            horizontalAlignment: Text.AlignHCenter
        }

        StyledSlider {
            id: positionSlider

            Layout.fillWidth: true
            value: Players.active ? Players.active.position / (Players.active.length || 1) : 0
            enabled: (Players.active?.canSeek ?? false) && !root.hasUnknownLength
            wavy: true
            animateWave: Players.active?.isPlaying ?? false
            waveFrequency: 5
            waveDuration: 2000
            interactionOnMove: false
            onInteraction: value => {
                const active = Players.active;
                if (active?.canSeek && active?.positionSupported)
                    active.position = value * active.length;
            }

            Binding {
                target: positionLabel
                property: "text"
                value: root.lengthStr(positionSlider.pos * (Players.active?.length ?? 0))
                when: positionSlider.dragging
            }
        }

        StyledText {
            Layout.preferredWidth: timeMetrics.width
            text: root.hasUnknownLength ? "--:--" : root.lengthStr(Players.active?.length ?? -1)
            color: Colours.palette.m3onSurfaceVariant
            font: timeMetrics.font
            horizontalAlignment: Text.AlignHCenter
        }
    }

    ButtonRow {
        Layout.topMargin: Tokens.spacing.small
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        IconButton {
            type: IconButton.Tonal
            icon: "shuffle"
            isRound: true
            shapeMorph: true
            checked: Players.active?.shuffle ?? false
            font: Tokens.font.icon.builders.medium.weight(Font.Medium).build()
            disabled: !Players.active?.shuffleSupported
            onClicked: Players.active.shuffle = !Players.active?.shuffle
            implicitWidth: Math.round(implicitHeight * 0.9)
        }

        IconButton {
            id: previousBtn

            type: IconButton.Tonal
            icon: "skip_previous"
            isRound: true
            shapeMorph: true
            font: Tokens.font.icon.large
            disabled: !Players.active?.canGoPrevious
            onClicked: Players.active?.previous()
        }

        IconButton {
            id: playPauseBtn

            icon: Players.active?.isPlaying ? "pause" : "play_arrow"
            isRound: true
            shapeMorph: true
            fillWidth: true
            checked: Players.active?.isPlaying ?? false
            font: Tokens.font.icon.large
            disabled: !Players.active?.canTogglePlaying
            onClicked: Players.active?.togglePlaying()
        }

        IconButton {
            id: nextBtn

            type: IconButton.Tonal
            icon: "skip_next"
            isRound: true
            shapeMorph: true
            font: Tokens.font.icon.large
            disabled: !Players.active?.canGoNext
            onClicked: Players.active?.next()
        }

        IconButton {
            type: IconButton.Tonal
            icon: Players.active?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
            isRound: true
            shapeMorph: true
            checked: Players.active?.loopState === MprisLoopState.Track || Players.active?.loopState === MprisLoopState.Playlist
            font: Tokens.font.icon.builders.medium.weight(Font.Medium).build()
            disabled: !Players.active?.loopSupported
            onClicked: {
                const state = Players.active.loopState;
                if (state === MprisLoopState.None)
                    Players.active.loopState = MprisLoopState.Track;
                else if (state === MprisLoopState.Track)
                    Players.active.loopState = MprisLoopState.Playlist;
                else
                    Players.active.loopState = MprisLoopState.None;
            }
            implicitWidth: Math.round(implicitHeight * 0.9)
        }
    }
}
