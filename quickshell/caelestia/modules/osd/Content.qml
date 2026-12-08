pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property ScreenState screenState

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness

    // Android-style: the "more" button under the sliders expands a row of per-app volume sliders
    property bool expanded: false
    readonly property var appStreams: Audio.streams.filter(n => (n.properties["media.class"] ?? "").startsWith("Stream/Output/Audio"))

    implicitWidth: outer.implicitWidth + Tokens.padding.large + outer.anchors.horizontalCenterOffset * 2
    implicitHeight: outer.implicitHeight + Tokens.padding.large * 2

    RowLayout {
    id: outer

    anchors.centerIn: parent
    anchors.horizontalCenterOffset: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large) / 2
    spacing: Tokens.spacing.medium

    // Per-app sliders (left of the main column)
    Repeater {
        model: root.expanded ? root.appStreams : []

        ColumnLayout {
            id: app

            required property PwNode modelData
            readonly property string iconName: modelData.properties["application.icon-name"]
                || DesktopEntries.heuristicLookup(Audio.getStreamName(modelData))?.icon
                || modelData.properties["application.process.binary"] || ""

            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spacing.small

            CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    const v = Audio.getStreamVolume(app.modelData);
                    Audio.setStreamVolume(app.modelData, v + (event.angleDelta.y > 0 ? 0.05 : -0.05));
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: Icons.getVolumeIcon(value, Audio.getStreamMuted(app.modelData))
                    value: Audio.getStreamVolume(app.modelData)
                    to: GlobalConfig.services.maxVolume
                    onMoved: Audio.setStreamVolume(app.modelData, value)
                }
            }

            // App icon; click to mute/unmute that app
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Tokens.sizes.osd.sliderWidth * 0.7
                implicitHeight: implicitWidth
                opacity: Audio.getStreamMuted(app.modelData) ? 0.4 : 1

                IconImage {
                    id: appIcon
                    anchors.fill: parent
                    source: Quickshell.iconPath(app.iconName, true)
                    visible: source != ""
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: "music_note"
                    color: Colours.palette.m3onSurfaceVariant
                }

                CustomMouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.setStreamMuted(app.modelData, !Audio.getStreamMuted(app.modelData))
                }
            }
        }
    }

    ColumnLayout {
        id: layout

        Layout.alignment: Qt.AlignTop
        spacing: Tokens.spacing.medium

        // Speaker volume
        CustomMouseArea {
            function onWheel(event: WheelEvent) {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            implicitWidth: Tokens.sizes.osd.sliderWidth
            implicitHeight: Tokens.sizes.osd.sliderHeight

            FilledSlider {
                anchors.fill: parent

                icon: Icons.getVolumeIcon(value, root.muted)
                value: root.volume
                to: GlobalConfig.services.maxVolume
                onMoved: Audio.setVolume(value)
            }
        }

        // Microphone volume
        WrappedLoader {
            shouldBeActive: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.screenState.session)

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    if (event.angleDelta.y > 0)
                        Audio.incrementSourceVolume();
                    else if (event.angleDelta.y < 0)
                        Audio.decrementSourceVolume();
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: Icons.getMicVolumeIcon(value, root.sourceMuted)
                    value: root.sourceVolume
                    to: GlobalConfig.services.maxVolume
                    onMoved: Audio.setSourceVolume(value)
                }
            }
        }

        // Brightness
        WrappedLoader {
            shouldBeActive: Config.osd.enableBrightness

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    const monitor = root.monitor;
                    if (!monitor)
                        return;
                    if (event.angleDelta.y > 0)
                        monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
                    else if (event.angleDelta.y < 0)
                        monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: `brightness_${(Math.round(value * 6) + 1)}`
                    value: root.brightness
                    onMoved: root.monitor?.setBrightness(value)
                }
            }
        }

        // "More" button: expand per-app volumes
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Tokens.sizes.osd.sliderWidth
            implicitHeight: Tokens.sizes.osd.sliderWidth * 0.8
            visible: root.appStreams.length > 0

            MaterialIcon {
                anchors.centerIn: parent
                text: root.expanded ? "close" : "more_horiz"
                color: Colours.palette.m3onSurfaceVariant
            }

            CustomMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }
    }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredHeight: shouldBeActive ? Tokens.sizes.osd.sliderHeight : 0
        opacity: shouldBeActive ? 1 : 0
        active: opacity > 0
        visible: active

        Behavior on Layout.preferredHeight {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
