pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Audio
import qs.Services.Theme

ColumnLayout {
    id: root

    required property PwNode audioNode

    property Component       customProperty
    property alias           slider: volumeSlider
    property bool            useCustomProperties: false

    PwObjectTracker {
        id: objectTracker

        objects: [root.audioNode]
    }

    Loader {
        Layout.alignment: Qt.AlignLeft
        Layout.fillHeight: true
        Layout.fillWidth: true
        active: root.useCustomProperties
        sourceComponent: root.customProperty
        visible: active
    }

    StyledText {
        id: nodeTitle

        Layout.alignment: Qt.AlignLeft
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        font.weight: Font.Medium
        text: AudioService.nodeDisplayName(root.audioNode)
        visible: text !== ""

        Tooltip {
            anchorItem: nodeTitle
            enabled: nodeTitle.truncated
            text: nodeTitle.text
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignCenter
        Layout.fillWidth: true

        StyledRect {
            id: muteButton

            Layout.alignment: Qt.AlignCenter
            implicitHeight: 30
            implicitWidth: 30
            radius: Appearance.rounding.full

            Icon {
                id: iconItem

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large * 1.5
                icon: AudioService.getIcon(root.audioNode)
                type: Icon.Material
                visible: icon !== ""
            }

            RippleMouseArea {
                id: mouseArea

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mouseEvent => {
                    if (mouseEvent.button === Qt.LeftButton)
                        AudioService.toggleMute(root.audioNode);
                }
                onWheel: mouseEvent => AudioService.wheelAction(mouseEvent, root.audioNode)
            }

            Tooltip {
                anchorItem: muteButton
                text: root.audioNode?.audio?.muted ? qsTr("Unmute") : qsTr("Mute")
            }
        }

        StyledSlider {
            id: volumeSlider

            Layout.fillWidth: true
            Layout.preferredHeight: 44
            popupValueFormat: AudioUtils.toPercent
            value: root.audioNode.audio.volume
            onMoved: root.audioNode.audio.volume = value
        }
    }
}
