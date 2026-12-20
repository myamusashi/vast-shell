pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    required property bool captureEnabled

    Flickable {
        id: flickable

        anchors.fill: parent
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: gridLayout.implicitHeight
        contentWidth: width
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        GridLayout {
            id: gridLayout

            columnSpacing: Appearance.spacing.normal
            columns: SharePickerService.resolvedOutputs.length <= 1 ? 1 : 2
            rowSpacing: Appearance.spacing.normal
            width: flickable.width

            Repeater {
                model: SharePickerService.resolvedOutputs
                delegate: ClippingRectangle {
                    id: monitorCard

                    required property var             modelData

                    readonly property HyprlandMonitor hyprMonitor: matchedScreen ? HyprlandService.monitorFor(matchedScreen) : null
                    readonly property bool            isSelected: SharePickerService.selectedOutputName === outputName
                    readonly property ShellScreen     matchedScreen: modelData.screen ?? null
                    readonly property real            monitorHeight: modelData.height > 0 ? modelData.height : (matchedScreen?.height ?? 1080)
                    readonly property real            monitorWidth: modelData.width > 0 ? modelData.width : (matchedScreen?.width ?? 1920)
                    readonly property real            monitorX: hyprMonitor?.x ?? matchedScreen?.x ?? modelData.x
                    readonly property real            monitorY: hyprMonitor?.y ?? matchedScreen?.y ?? modelData.y
                    readonly property string          outputName: modelData.name ?? ""

                    Layout.fillWidth: true
                    Layout.preferredHeight: {
                        if (SharePickerService.resolvedOutputs.length <= 1)
                            return Math.max(240, Math.min(340, flickable.height - 8));
                        return 210;
                    }
                    border.color: {
                        if (isSelected)
                            return ColorsService.m3Colors.m3Primary;
                        if (cardHoverHandler.hovered)
                            return ColorsService.m3Colors.m3Outline;
                        return ColorsService.m3Colors.m3OutlineVariant;
                    }
                    border.width: isSelected ? 2 : 1
                    color: "transparent"
                    radius: Appearance.rounding.normal

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        DesktopPreviewCanvas {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            captureEnabled: root.captureEnabled
                            monitorHeight: monitorCard.monitorHeight
                            monitorWidth: monitorCard.monitorWidth
                            monitorX: monitorCard.monitorX
                            monitorY: monitorCard.monitorY
                            toplevels: SharePickerService.toplevelsForMonitor(monitorCard.outputName, monitorCard.hyprMonitor)
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            color: {
                                if (monitorCard.isSelected)
                                    return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.18);
                                return ColorsService.m3Colors.m3SurfaceContainerHighest;
                            }
                            radius: 0

                            RowLayout {

                                anchors {
                                    fill: parent
                                    leftMargin: Appearance.padding.normal
                                    rightMargin: Appearance.padding.normal
                                }

                                spacing: Appearance.spacing.small

                                Icon {
                                    color: {
                                        if (monitorCard.isSelected)
                                            return ColorsService.m3Colors.m3Primary;
                                        return ColorsService.m3Colors.m3OnSurfaceVariant;
                                    }
                                    font.pixelSize: Appearance.fonts.size.medium
                                    themedIcon: IconMap.monitor
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.normal
                                    font.weight: Font.DemiBold
                                    text: monitorCard.outputName
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: `${monitorCard.modelData.width}×${monitorCard.modelData.height}`
                                    visible: monitorCard.modelData.width > 0 && monitorCard.modelData.height > 0
                                }

                                StyledRect {
                                    color: ColorsService.m3Colors.m3SecondaryContainer
                                    implicitHeight: 20
                                    implicitWidth: workspaceBadgeText.implicitWidth + 12
                                    radius: Appearance.rounding.full
                                    visible: (monitorCard.hyprMonitor?.activeWorkspace?.name ?? "") !== ""

                                    StyledText {
                                        id: workspaceBadgeText

                                        anchors.centerIn: parent
                                        color: ColorsService.m3Colors.m3OnSecondaryContainer
                                        font.pixelSize: Appearance.fonts.size.small - 1
                                        font.weight: Font.Medium
                                        text: qsTr("WS %1").arg(monitorCard.hyprMonitor?.activeWorkspace?.name ?? "")
                                    }
                                }
                            }
                        }
                    }

                    HoverHandler {
                        id: cardHoverHandler

                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SharePickerService.setSelectedTarget({
                            kind: "screen",
                            outputName: monitorCard.outputName
                        })
                        onDoubleClicked: SharePickerService.confirmTarget({
                            kind: "screen",
                            outputName: monitorCard.outputName
                        })
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small
        visible: SharePickerService.resolvedOutputs.length === 0

        Icon {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: 40
            themedIcon: IconMap.desktopAccessDisabled
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("No monitors available")
        }
    }
}
