pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services.Capture
import qs.Services.Theme
import qs.Core.Utils

WrapperItem {
    id: root

    signal openHistory

    clip: true
    implicitHeight: flickable.contentHeight

    Flickable {
        id: flickable

        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: columnLayout.implicitHeight
        contentWidth: width
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: columnLayout

            spacing: Appearance.spacing.small
            width: flickable.width

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                leftPadding: Appearance.margin.smaller
                text: qsTr("Capture")
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                columnSpacing: Appearance.spacing.small
                rowSpacing: Appearance.spacing.small

                Repeater {
                    model: ScreenCaptureService.screenshotOptions
                    delegate: CaptureRow {
                        required property var modelData

                        Layout.fillWidth: true
                        iconName: modelData.icon
                        label: modelData.name
                        onTriggered: {
                            modelData.action();
                            GlobalStates.isRecordingPanelOpen = false;
                        }
                    }
                }
            }

            Item {
                Layout.preferredHeight: Appearance.spacing.small
            }

            StyledRect {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(32, Appearance.margin.normal + Appearance.fonts.size.larger)
                color: historyRowMouseArea.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.05) : "transparent"
                radius: Appearance.rounding.small

                RowLayout {
                    spacing: Appearance.spacing.small

                    anchors {
                        fill: parent
                        leftMargin: Appearance.margin.smaller
                        rightMargin: Appearance.margin.smaller
                    }

                    Icon {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.larger
                        themedIcon: IconMap.history
                        type: Icon.Material
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.large
                        text: qsTr("Captures")
                    }

                    Icon {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.larger
                        themedIcon: IconMap.chevronRight
                        type: Icon.Material
                    }
                }

                RippleMouseArea {
                    id: historyRowMouseArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.openHistory()
                }
            }
        }
    }

    component CaptureRow: StyledRect {
        id: captureRow

        required property string iconName
        required property string label

        signal                   triggered

        Layout.fillWidth: true
        Layout.preferredWidth: 0
        Layout.preferredHeight: Math.max(36, Math.ceil(row.implicitHeight) + Appearance.padding.normal * 2)
        color: rowMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.05) : "transparent"
        radius: Appearance.rounding.small

        RowLayout {
            id: row

            spacing: Appearance.spacing.small

            anchors {
                fill: parent
                leftMargin: Appearance.margin.smaller
                rightMargin: Appearance.margin.smaller
            }

            Icon {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.larger
                icon: captureRow.iconName
                type: Icon.Material
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                text: captureRow.label
                maximumLineCount: 3
                wrapMode: Text.Wrap
            }
        }

        RippleMouseArea {
            id: rowMouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: captureRow.triggered()
        }
    }
}
