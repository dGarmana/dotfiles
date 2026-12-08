import QtQuick
import Quickshell
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.services
import qs.utils

StyledClippingRect {
    id: root

    property real animPerc: UPower.displayDevice.percentage

    color: Colours.palette.m3secondaryContainer
    radius: Tokens.rounding.large

    implicitWidth: Config.dashboard.performance.showCpu || (Config.dashboard.performance.showGpu && Gpu.type !== GpuType.None) || Config.dashboard.performance.showStorage || Config.dashboard.performance.showMemory ? Tokens.sizes.dashboard.perfBattWidth : Tokens.sizes.dashboard.perfBattWidthSingle
    implicitHeight: Tokens.sizes.dashboard.perfBattHeight

    // Battery wear from sysfs, shown under the "Battery" title
    property string healthStr: ""

    Process {
        running: true
        command: ["sh", Quickshell.env("HOME") + "/.config/battery-limit/health.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [pct, cycles] = text.trim().split(" ");
                if (pct && pct !== "?")
                    root.healthStr = `${pct}% health` + (+cycles ? `\n${cycles} cycles` : "");
            }
        }
    }

    Behavior on animPerc {
        Anim {}
    }

    Contents {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.medium

        accentColour: Colours.palette.m3primary
        health: root.healthStr
        textColour: Colours.palette.m3onSurface
        subTextColour: Colours.palette.m3onSurfaceVariant
    }

    StyledRect {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        implicitHeight: parent.height * root.animPerc

        color: Colours.palette.m3secondary
        radius: Tokens.rounding.extraSmall
        clip: true

        Contents {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: layout.anchors.margins
            height: layout.height

            accentColour: Colours.palette.m3primaryContainer
            health: root.healthStr
            textColour: Colours.palette.m3onSecondary
            subTextColour: Colours.palette.m3secondaryContainer
        }
    }

    component Contents: ColumnLayout {
        id: contents

        required property color accentColour
        required property string health
        required property color textColour
        required property color subTextColour
        readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state)

        spacing: 0

        MaterialIcon {
            Layout.leftMargin: -Tokens.padding.extraSmall
            text: "battery_full"
            color: contents.accentColour
            fontStyle: Tokens.font.icon.large
        }

        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Battery")
            color: contents.textColour
            font: Tokens.font.body.medium
        }

        StyledText {
            Layout.fillWidth: true
            visible: contents.health !== ""
            text: contents.health
            color: contents.subTextColour
            font: Tokens.font.label.small
            elide: Text.ElideRight
        }

        Item {
            Layout.fillHeight: true
        }

        StyledText {
            Layout.alignment: Qt.AlignRight
            text: {
                if (UPower.displayDevice.state === UPowerDeviceState.FullyCharged)
                    return Tr.trCtx("Full", "battery state");

                if (contents.charging)
                    return Tr.trCtx("Charging", "battery state");

                const s = UPower.displayDevice.timeToEmpty;
                if (s === 0)
                    return "...";

                const hr = Math.floor(s / 3600);
                const min = Math.floor((s % 3600) / 60);
                if (hr > 0)
                    // TRANSLATORS: %1 = hours, %2 = minutes
                    return Tr.trCtx("%1h %2m", "battery time remaining").arg(hr).arg(min);

                // TRANSLATORS: %1 = minutes
                return Tr.trCtx("%1m", "battery time remaining").arg(min);
            }
            color: contents.subTextColour
            font: Tokens.font.body.small
            animate: true
        }

        StyledText {
            readonly property real rate: Math.abs(UPower.displayDevice.changeRate)
            Layout.alignment: Qt.AlignRight
            visible: rate > 0.05
            text: (contents.charging ? "+" : "") + rate.toFixed(1) + " W"
            color: contents.subTextColour
            font: Tokens.font.body.small
        }

        RowLayout {
            Layout.topMargin: -Tokens.padding.extraSmall
            Layout.bottomMargin: -Tokens.padding.small
            Layout.rightMargin: -Tokens.padding.extraSmall
            Layout.alignment: Qt.AlignRight
            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                text: "bolt"
                color: contents.accentColour
                fontStyle: Tokens.font.icon.large
                fill: 1

                scale: contents.charging ? 1 : 0
                opacity: contents.charging ? 1 : 0

                Behavior on scale {
                    Anim {
                        type: Anim.FastSpatial
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }

            StyledText {
                text: Strings.percentOne(UPower.displayDevice.percentage)
                color: contents.accentColour
                font: Tokens.font.headline.medium
            }
        }
    }
}
