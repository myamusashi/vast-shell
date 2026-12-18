import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Capture
import qs.Services.Theme

StyledRect {
    id: root

    property bool compactMode: false

    Layout.alignment: Qt.AlignCenter
    color: "transparent"
    implicitWidth: row.width
    visible: ScreenRecorderService.isRecording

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
                icon: "screen_record"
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
                icon: "stop_circle"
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

    Tooltip {
        anchorItem: root
        text: {
            const elapsed = FormatTimeUtils.formatDuration(ScreenRecorderService.recordingElapsedSeconds);
            const state   = ScreenRecorderService.isPaused ? qsTr(" (Paused)") : "";
            return qsTr("Click icon to stop recording · %1%2").arg(elapsed).arg(state);
        }
    }
}
