pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Capture
import qs.Services.Theme
import qs.Widgets.Bar.Record

StyledRect {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null
    property real                  previewTargetX: 0
    property bool                  triggerHovered: false

    Layout.alignment: Qt.AlignVCenter
    color: "transparent"
    implicitHeight: parent ? parent.height : row.implicitHeight
    implicitWidth: row.implicitWidth
    visible: ScreenRecorderService.isRecording
    onWidthChanged: {
        if (root.notchController)
            root.notchController.updateRecordAnchorX(root.notchController.centerXOf(root));
        else if (root.triggerHovered)
            root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
    }
    onXChanged: {
        if (root.notchController)
            root.notchController.updateRecordAnchorX(root.notchController.centerXOf(root));
        else if (root.triggerHovered)
            root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.notchController) {
                if (hovered)
                    root.notchController.enterRecord(root.notchController.centerXOf(root));
                else
                    root.notchController.leaveTrigger("record");
                return;
            }
            if (hovered)
                root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
            root.triggerHovered = hovered;
        }
    }

    RecordPreview {
        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.previewTargetX
        triggerHovered: !root.notchController && root.triggerHovered
    }

    TextMetrics {
        id: maxDurationMetrics

        font: durationLabel.font
        text: "00:00"
    }

    RowLayout {
        id: row

        anchors.centerIn: parent

        Item {
            id: iconStatus

            property bool isHovering: false

            Layout.preferredHeight: 22
            Layout.preferredWidth: 22
            Behavior on scale {
                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }

            Icon {
                id: recordIcon

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnPrimary
                font.pixelSize: Appearance.fonts.size.normal
                themedIcon: IconMap.screenRecord
                opacity: iconStatus.isHovering ? 0 : 1
                scale: iconStatus.isHovering ? 0.5 : 1.0
                type: Icon.Material
                Behavior on opacity {
                    NAnim {
                        duration: Appearance.animations.durations.small
                    }
                }
                Behavior on scale {
                    NAnim {
                        duration: Appearance.animations.durations.small
                    }
                }
            }

            Icon {
                id: stopIcon

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnPrimary
                font.pixelSize: Appearance.fonts.size.normal
                themedIcon: IconMap.stopCircle
                opacity: iconStatus.isHovering ? 1 : 0
                scale: iconStatus.isHovering ? 1.0 : 0.5
                type: Icon.Material
                Behavior on opacity {
                    NAnim {
                        duration: Appearance.animations.durations.small
                    }
                }
                Behavior on scale {
                    NAnim {
                        duration: Appearance.animations.durations.small
                    }
                }
            }

            HoverHandler {
                id: hoverArea

                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: {
                    if (hovered)
                        iconStatus.isHovering = true;
                    else
                        iconStatus.isHovering = false;
                }
            }

            TapHandler {
                id: tapHandler

                onTapped: ScreenRecorderService.stopRecording()
            }
        }

        StyledText {
            id: durationLabel

            Layout.minimumWidth: root.compactMode ? Math.ceil(maxDurationMetrics.advanceWidth) : 0
            color: ColorsService.m3Colors.m3OnBackground
            font.bold: true
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: root.compactMode ? Text.AlignRight : Text.AlignLeft
            text: FormatTimeUtils.formatDuration(ScreenRecorderService.recordingElapsedSeconds)
        }
    }
}
