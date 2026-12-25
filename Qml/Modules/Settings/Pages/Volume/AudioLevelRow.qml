pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire

import qs.Core.Configs
import qs.Components.Base
import qs.Components.Tooltip
import qs.Services.Audio
import qs.Services.Theme
import qs.Modules.Settings.Components

ColumnLayout {
    id: root

    required property PwNode node

    readonly property real   peak: peakMonitor.peak
    readonly property real   vol: node.audio.volume

    property bool            isCurrent: false
    property bool            selectable: false

    signal                   defaultRequested

    function                 dbText(v) {
        if (v <= 0.00001)
            return "-∞ dB";
        const db = 20 * Math.log10(v);
        return (db >= 0 ? "+" : "") + db.toFixed(1) + " dB";
    }

    PwObjectTracker {
        id: objectTracker

        objects: [root.node]
    }

    PwNodePeakMonitor {
        id: peakMonitor

        enabled: Configs.audio.showPeakLevels
        node: root.node
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: root.selectable
            visible: active
            sourceComponent: StyledRect {
                id: defaultIndicator

                Layout.preferredHeight: 18
                Layout.preferredWidth: 18
                border.color: ColorsService.m3Colors.m3Primary
                border.width: 2
                color: root.isCurrent ? ColorsService.m3Colors.m3Primary : "transparent"
                radius: width / 2

                TapHandler {
                    onTapped: root.defaultRequested()
                }

                Tooltip {
                    anchorItem: defaultIndicator
                    text: root.isCurrent ? qsTr("Default device") : qsTr("Set as default")
                }
            }
        }

        StyledRect {
            id: muteButton

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: 32
            Layout.preferredWidth: 32
            radius: Appearance.rounding.full

            Icon {
                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                icon: AudioService.getIcon(root.node)
            }

            RippleMouseArea {
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton)
                        AudioService.toggleMute(root.node);
                }
                onWheel: mouse => AudioService.wheelAction(mouse, root.node)
            }

            Tooltip {
                anchorItem: muteButton
                text: root.node?.audio?.muted ? qsTr("Unmute") : qsTr("Mute")
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                id: deviceNameText

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                text: AudioService.nodeDisplayName(root.node)

                Tooltip {
                    anchorItem: deviceNameText
                    enabled: deviceNameText.truncated
                    text: deviceNameText.text
                }
            }

            StyledText {
                id: percentText

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: AudioUtils.toPercent(root.vol) + "% · " + root.dbText(root.vol)
            }
        }
    }

    SettingsSlider {
        id: volumeSlider

        Layout.fillWidth: true
        from: 0
        popupValueFormat: v => AudioUtils.toPercent(v) + "%"
        stepSize: 0.01
        to: 1.5
        value: root.vol
        onMoved: root.node.audio.volume = value
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 4
        color: ColorsService.m3Colors.m3SurfaceContainerHighest
        radius: height / 2
        visible: Configs.audio.showPeakLevels

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.top: parent.top
            color: root.peak > 0.98 ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary
            opacity: root.node.audio.muted ? 0.25 : 1.0
            radius: parent.radius
            width: parent.width * Math.min(root.peak, 1.0)
        }
    }
}
