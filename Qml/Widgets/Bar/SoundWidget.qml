pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Services.Audio
import qs.Services.Theme

StyledRect {
    id: root

    readonly property PwNode audioNode: Pipewire.defaultAudioSink

    property bool            compactMode: false

    color: "transparent"
    implicitHeight: parent.height
    implicitWidth: container.width + Appearance.padding.small
    radius: 6
    Behavior on implicitWidth {
        enabled: !root.compactMode

        NAnim {}
    }

    TextMetrics {
        id: maxVolumeMetrics

        font: volumeLabel.font
        text: "100%"
    }

    InlineRow {
        id: container

        spacing: 4

        Icon {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnBackground
            font.pixelSize: Appearance.fonts.size.normal
            icon: AudioService.getIcon(root.audioNode)
            type: Icon.Material
        }

        StyledText {
            id: volumeLabel

            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: root.compactMode ? Math.ceil(maxVolumeMetrics.advanceWidth) : 0
            color: ColorsService.m3Colors.m3OnBackground
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: root.compactMode ? Text.AlignRight : Text.AlignLeft
            text: (root.audioNode.audio.volume * 100).toFixed(0) + "%"
        }
    }

    RippleMouseArea {
        acceptedButtons: Qt.MiddleButton | Qt.LeftButton
        anchors.fill: parent
        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.MiddleButton)
                AudioService.toggleMute(root.audioNode);
            else if (mouseEvent.button === Qt.LeftButton)
                GlobalStates.toggleOSD("volume");
        }
        onWheel: mouseEvent => AudioService.wheelAction(mouseEvent, root.audioNode)
    }

    Tooltip {
        anchorItem: root
        text: {
            const name = AudioService.nodeDisplayName(root.audioNode) || qsTr("Audio");
            if (!root.audioNode?.audio)
                return name;
            const state = root.audioNode.audio.muted ? qsTr("Muted") : Math.round(root.audioNode.audio.volume * 100) + "%";
            return qsTr("%1 · %2").arg(name).arg(state);
        }
    }
}
