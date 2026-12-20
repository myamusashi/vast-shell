pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

import qs.Components.Base
import qs.Components.Drawer
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Audio
import qs.Services.Theme
import qs.Widgets.Bar.Audio

StyledRect {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    readonly property PwNode       audioNode: Pipewire.defaultAudioSink

    property bool                  compactMode: false
    property var                   notchController: null
    property real                  previewTargetX: 0

    function                       syncPreviewAnchor(): void {
        if (root.notchController) {
            if (root.notchController.activeHoverPanel === "audio")
                root.notchController.setPanelAnchorX("audio", root.notchController.centerXOf(root));
        } else if (hoverHandler.hovered) {
            root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
        }
    }

    color: "transparent"
    implicitHeight: parent.height
    implicitWidth: container.width + Appearance.padding.small
    radius: 6
    onWidthChanged: root.syncPreviewAnchor()
    onXChanged: root.syncPreviewAnchor()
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
            icon: root.audioNode?.audio ? AudioService.getIcon(root.audioNode) : ""
            themedIcon: root.audioNode?.audio ? null : IconMap.volumeOff
            type: Icon.Material
        }

        StyledText {
            id: volumeLabel

            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: root.compactMode ? Math.ceil(maxVolumeMetrics.advanceWidth) : 0
            color: ColorsService.m3Colors.m3OnBackground
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: root.compactMode ? Text.AlignRight : Text.AlignLeft
            text: root.audioNode?.audio ? (root.audioNode.audio.volume * 100).toFixed(0) + "%" : "—"
        }
    }

    HoverHandler {
        id: hoverHandler

        onHoveredChanged: {
            if (!root.notchController)
                root.syncPreviewAnchor();
            else if (hovered)
                root.notchController.enterAudio(root.notchController.centerXOf(root));
            else
                root.notchController.leaveTrigger("audio");
        }
    }

    AudioPreview {
        id: audioPreview

        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.previewTargetX
        triggerHovered: !root.notchController && hoverHandler.hovered
    }

    RippleMouseArea {
        acceptedButtons: Qt.MiddleButton | Qt.LeftButton
        anchors.fill: parent
        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.MiddleButton && root.audioNode?.audio)
                AudioService.toggleMute(root.audioNode);
            else if (mouseEvent.button === Qt.LeftButton)
                GlobalStates.toggleOSD("volume");
        }
        onWheel: mouseEvent => {
            if (root.audioNode?.audio)
                AudioService.wheelAction(mouseEvent, root.audioNode);
        }
    }

    Tooltip {
        anchorItem: root
        enabled: !audioPreview.showing && root.notchController?.activePanel !== "audio"
        text: {
            const name = AudioService.nodeDisplayName(root.audioNode) || qsTr("Audio");
            if (!root.audioNode?.audio)
                return name;
            const state = root.audioNode.audio.muted ? qsTr("Muted") : Math.round(root.audioNode.audio.volume * 100) + "%";
            return qsTr("%1 · %2").arg(name).arg(state);
        }
    }
}
