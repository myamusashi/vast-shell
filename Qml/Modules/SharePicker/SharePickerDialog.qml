pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Capture
import qs.Services.Theme

LazyLoader {
    id: root

    readonly property bool canConfirmSelection: SharePickerService.activeTab === 3 || SharePickerService.selectedTarget !== null
    readonly property var  tabItems: [
        {
            icon: "monitor",
            label: qsTr("Monitor")
        },
        {
            icon: "workspaces",
            label: qsTr("Workspace")
        },
        {
            icon: "web_asset",
            label: qsTr("Window")
        },
        {
            icon: "crop",
            label: qsTr("Region")
        }
    ]

    component: PanelWindow {
        id: dialogWindow

        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: LayerNamespaces.sharePicker
        color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.38)
        exclusionMode: ExclusionMode.Ignore
        screen: FocusedMonitorState.targetScreen
        BackgroundEffect.blurRegion: Region {
            item: dialogCard
            radius: dialogCard.radius
        }
        HyprlandWindow.visibleMask: Region {
            item: dialogWindow.contentItem
        }
        Component.onCompleted: {
            // Defer focus one tick until the layer-shell surface acquires exclusive keyboard focus.
            Qt.callLater(() => dialogCard.forceActiveFocus());
        }
        Component.onDestruction: {
            if (SharePickerService.hasPendingRequest && !SharePickerService.regionSelectionActive)
                SharePickerService.cancel();
        }

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => {
                const outsideX = mouse.x < dialogCard.x || mouse.x > dialogCard.x + dialogCard.width;
                const outsideY = mouse.y < dialogCard.y || mouse.y > dialogCard.y + dialogCard.height;
                if (outsideX || outsideY)
                    SharePickerService.cancel();
            }
        }

        StyledRect {
            id: dialogCard

            readonly property int maximumCardHeight: Math.max(360, Math.floor(dialogWindow.height - 64))
            readonly property int maximumCardWidth: Math.max(460, Math.floor(dialogWindow.width - 64))

            border.color: ColorsService.m3Colors.m3Outline
            border.width: 1
            clip: true
            color: ColorsService.overlayColor(ColorsService.m3Colors.m3SurfaceTint, ColorsService.m3Colors.m3SurfaceContainerHigh, Configs.generals.alpha)
            focus: true
            height: Math.min(maximumCardHeight, 580)
            radius: Appearance.rounding.large
            width: Math.min(maximumCardWidth, 820)
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            Keys.onEnterPressed: event => {
                SharePickerService.confirmCurrentAction();
                event.accepted = true;
            }
            Keys.onEscapePressed: event => {
                SharePickerService.cancel();
                event.accepted = true;
            }
            Keys.onReturnPressed: event => {
                SharePickerService.confirmCurrentAction();
                event.accepted = true;
            }

            ColumnLayout {
                id: cardLayout

                anchors {
                    fill: parent
                    margins: Appearance.padding.larger
                }

                spacing: Appearance.spacing.normal

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    StyledRect {
                        Layout.preferredHeight: 40
                        Layout.preferredWidth: 40
                        color: ColorsService.m3Colors.m3PrimaryContainer
                        radius: Appearance.rounding.full

                        Icon {
                            anchors.centerIn: parent
                            color: ColorsService.m3Colors.m3OnPrimaryContainer
                            font.pixelSize: Appearance.fonts.size.larger
                            themedIcon: IconMap.cast
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.large
                            font.weight: Font.Bold
                            text: qsTr("Share Screen")
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Choose a monitor, workspace, window, or region to share")
                        }
                    }

                    StyledRect {
                        id: closeButton

                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 32
                        color: closeMouseArea.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Error, 0.18) : "transparent"
                        radius: Appearance.rounding.full

                        Icon {
                            anchors.centerIn: parent
                            color: {
                                if (closeMouseArea.containsMouse)
                                    return ColorsService.m3Colors.m3Error;
                                return ColorsService.m3Colors.m3OnSurfaceVariant;
                            }
                            font.pixelSize: Appearance.fonts.size.large
                            themedIcon: IconMap.close
                        }

                        RippleMouseArea {
                            id: closeMouseArea

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            layerColor: ColorsService.m3Colors.m3Error
                            layerRadius: closeButton.radius
                            onClicked: SharePickerService.cancel()
                        }
                    }
                }

                ConnectedButtonGroup {
                    id: tabGroup

                    Layout.fillWidth: true
                    currentIndex: SharePickerService.activeTab
                    fillWidth: true
                    model: root.tabItems
                    onClicked: index => SharePickerService.setActiveTab(index)
                }

                Item {
                    id: viewContainer

                    Layout.fillHeight: true
                    Layout.fillWidth: true

                    MonitorPickerView {
                        anchors.fill: parent
                        captureEnabled: visible
                        visible: SharePickerService.activeTab === 0
                    }

                    WorkspacePickerView {
                        anchors.fill: parent
                        captureEnabled: visible
                        visible: SharePickerService.activeTab === 1
                    }

                    WindowPickerView {
                        anchors.fill: parent
                        captureEnabled: visible
                        visible: SharePickerService.activeTab === 2
                    }

                    RegionPickerView {
                        anchors.fill: parent
                        captureEnabled: visible
                        visible: SharePickerService.activeTab === 3
                    }
                }

                StyledRect {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OutlineVariant
                    implicitHeight: 1
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.normal

                    RowLayout {
                        spacing: Appearance.spacing.small

                        StyledSwitch {
                            id: restoreTokenSwitch

                            checked: SharePickerService.allowToken
                            onToggled: SharePickerService.setAllowToken(checked)
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Allow restore token")
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ExtendedFloatingButton {
                        color: "transparent"
                        text: qsTr("Cancel")
                        textColor: ColorsService.m3Colors.m3OnSurfaceVariant
                        onClicked: SharePickerService.cancel()
                    }

                    ExtendedFloatingButton {
                        enabled: root.canConfirmSelection
                        text: SharePickerService.activeTab === 3 ? qsTr("Select Region") : qsTr("Share")
                        onClicked: SharePickerService.confirmCurrentAction()
                    }
                }
            }
        }
    }
}
