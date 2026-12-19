pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.Theme

Item {
    id: root

    required property bool captureEnabled

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.normal

        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true

            RowLayout {
                anchors.centerIn: parent
                spacing: Appearance.spacing.normal
                width: Math.min(parent.width, Math.max(260, Quickshell.screens.length * 260))

                Repeater {
                    model: Quickshell.screens
                    delegate: ClippingRectangle {
                        id: screenPreview

                        required property ShellScreen     modelData

                        readonly property HyprlandMonitor hyprMonitor: HyprlandService.monitorFor(modelData)

                        Layout.fillWidth: true
                        Layout.maximumWidth: 340
                        Layout.preferredHeight: 190
                        border.color: previewHover.hovered ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OutlineVariant
                        border.width: previewHover.hovered ? 2 : 1
                        color: "transparent"
                        radius: Appearance.rounding.normal

                        DesktopPreviewCanvas {
                            anchors.fill: parent
                            captureEnabled: root.captureEnabled
                            monitorHeight: screenPreview.modelData.height
                            monitorWidth: screenPreview.modelData.width
                            monitorX: screenPreview.hyprMonitor?.x ?? screenPreview.modelData.x
                            monitorY: screenPreview.hyprMonitor?.y ?? screenPreview.modelData.y
                            toplevels: SharePickerService.toplevelsForMonitor(screenPreview.modelData.name, screenPreview.hyprMonitor)
                        }

                        StyledRect {

                            anchors {
                                bottom: parent.bottom
                                left: parent.left
                                right: parent.right
                            }

                            color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.9)
                            height: 28
                            radius: 0

                            StyledText {
                                anchors.centerIn: parent
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.small
                                font.weight: Font.Medium
                                text: `${screenPreview.modelData.name} (${screenPreview.modelData.width}×${screenPreview.modelData.height})`
                            }
                        }

                        HoverHandler {
                            id: previewHover

                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SharePickerService.openRegionSelection()
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Appearance.padding.normal
            spacing: Appearance.spacing.small

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Click below or pick a monitor above to drag a capture region on screen. Press Esc to return here.")
            }

            ExtendedFloatingButton {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Select Region on Screen")
                onClicked: SharePickerService.openRegionSelection()
            }
        }
    }
}
