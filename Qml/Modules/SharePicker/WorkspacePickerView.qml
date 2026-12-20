pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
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
        visible: SharePickerService.workspacesSupported
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        GridLayout {
            id: gridLayout

            columnSpacing: Appearance.spacing.normal
            columns: 2
            rowSpacing: Appearance.spacing.normal
            width: flickable.width

            Repeater {
                model: SharePickerService.workspaceEntries
                delegate: ClippingRectangle {
                    id: workspaceCard

                    required property var         modelData

                    readonly property var         hyprMonitor: matchedScreen ? HyprlandService.monitorFor(matchedScreen) : null
                    readonly property var         hyprWorkspace: SharePickerService.findHyprlandWorkspace(workspaceName)
                    readonly property bool        isSelected: SharePickerService.selectedWorkspaceKey === `${trackerId}:${workspaceName}`
                    readonly property ShellScreen matchedScreen: SharePickerService.findScreenForOutputs(modelData.outputs ?? [], hyprWorkspace)
                    readonly property real        monitorHeight: matchedScreen?.height ?? 1080
                    readonly property real        monitorWidth: matchedScreen?.width ?? 1920
                    readonly property real        monitorX: hyprMonitor?.x ?? matchedScreen?.x ?? 0
                    readonly property real        monitorY: hyprMonitor?.y ?? matchedScreen?.y ?? 0
                    readonly property string      outputLabel: {
                        const outputs = modelData.outputs ?? [];
                        if (outputs.length > 0)
                            return outputs.join(", ");
                        return matchedScreen?.name ?? "";
                    }
                    readonly property string      trackerId: modelData.trackerId ?? "0"
                    readonly property string      workspaceName: modelData.name ?? ""
                    readonly property var         workspaceToplevels: SharePickerService.toplevelsForWorkspace(workspaceName, hyprWorkspace)

                    Layout.fillWidth: true
                    Layout.preferredHeight: 196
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
                            monitorHeight: workspaceCard.monitorHeight
                            monitorWidth: workspaceCard.monitorWidth
                            monitorX: workspaceCard.monitorX
                            monitorY: workspaceCard.monitorY
                            toplevels: workspaceCard.workspaceToplevels
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            color: {
                                if (workspaceCard.isSelected)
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
                                        if (workspaceCard.isSelected)
                                            return ColorsService.m3Colors.m3Primary;
                                        return ColorsService.m3Colors.m3OnSurfaceVariant;
                                    }
                                    font.pixelSize: Appearance.fonts.size.medium
                                    themedIcon: IconMap.workspaces
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.normal
                                    font.weight: Font.DemiBold
                                    text: qsTr("Workspace %1").arg(workspaceCard.workspaceName)
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: workspaceCard.outputLabel
                                    visible: workspaceCard.outputLabel !== ""
                                }

                                StyledRect {
                                    color: ColorsService.m3Colors.m3SecondaryContainer
                                    implicitHeight: 20
                                    implicitWidth: windowCountText.implicitWidth + 12
                                    radius: Appearance.rounding.full

                                    StyledText {
                                        id: windowCountText

                                        anchors.centerIn: parent
                                        color: ColorsService.m3Colors.m3OnSecondaryContainer
                                        font.pixelSize: Appearance.fonts.size.small - 1
                                        font.weight: Font.Medium
                                        text: qsTr("%1 win").arg(workspaceCard.workspaceToplevels.length)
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
                            kind: "workspace",
                            trackerId: workspaceCard.trackerId,
                            workspaceName: workspaceCard.workspaceName,
                            outputs: workspaceCard.modelData.outputs ?? []
                        })
                        onDoubleClicked: SharePickerService.confirmTarget({
                            kind: "workspace",
                            trackerId: workspaceCard.trackerId,
                            workspaceName: workspaceCard.workspaceName,
                            outputs: workspaceCard.modelData.outputs ?? []
                        })
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small
        visible: !SharePickerService.workspacesSupported
        width: Math.min(parent.width - Appearance.padding.larger * 2, 420)

        Icon {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: 40
            themedIcon: IconMap.workspaces
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.medium
            font.weight: Font.DemiBold
            text: qsTr("Workspace sharing unavailable")
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Workspace capture requires xdg-desktop-portal-hyprland 1.5.0 or newer.")
            wrapMode: Text.Wrap
        }
    }
}
