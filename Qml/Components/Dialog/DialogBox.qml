pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Services.Theme

LazyLoader {
    id: root

    required property Component body
    required property Component header

    property string             acceptedText: qsTr("Yes")
    property int                cardPaddingHeight: 40
    property int                cardPaddingWidth: 60
    property int                contentMaxWidth: 420
    property int                contentMinWidth: 300
    property int                contentSpacing: Appearance.spacing.large
    property bool               needKeyboardFocus: true
    property string             rejectedText: qsTr("No")

    signal                      accepted
    signal                      rejected

    activeAsync: false
    component: PanelWindow {
        id: panel

        property bool appeared: false

        BackgroundEffect.blurRegion: Region {
            item: dialogCard
            radius: dialogCard.radius
        }
        HyprlandWindow.visibleMask: Region {
            item: panel.contentItem
        }
        WlrLayershell.keyboardFocus: root.needKeyboardFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        screen: FocusedMonitorState.hasPrimaryMonitor ? FocusedMonitorState.targetScreen : null
        Component.onCompleted: appeared = true

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        TabNavigator {
            id: tabNav

            defaultItem: acceptButton
            scope: column
            Component.onCompleted: {
                Qt.callLater(() => tabNav.firstFocus());
            }
        }

        Rectangle {
            id: scrim

            anchors.fill: parent
            color: ColorsService.m3Colors.m3Scrim
            opacity: panel.appeared ? 0.32 : 0.0
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Default
                }
            }

            TapHandler {
                onTapped: root.rejected()
            }
        }

        Item {
            id: dialogHost

            readonly property int maxCardHeight: Math.max(120, Math.floor(panel.height - 32))
            readonly property int maxCardWidth: Math.max(240, Math.floor(panel.width - 32))

            height: Math.min(maxCardHeight, Math.ceil(column.height + root.cardPaddingHeight))
            opacity: panel.appeared ? 1.0 : 0.0
            scale: panel.appeared ? 1.0 : 0.92
            width: Math.min(maxCardWidth, Math.ceil(column.width + root.cardPaddingWidth))
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2) + (panel.appeared ? 0 : 14)
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on scale {
                SpatialAnim {
                    speed: SpatialAnim.Default
                }
            }
            Behavior on y {
                SpatialAnim {
                    speed: SpatialAnim.Default
                }
            }

            Elevation {
                anchors.fill: dialogCard
                level: 3
                radius: dialogCard.radius
            }

            StyledRect {
                id: dialogCard

                anchors.fill: parent
                border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.65)
                border.width: 1
                clip: true
                color: ColorsService.overlayColor(ColorsService.m3Colors.m3SurfaceTint, ColorsService.m3Colors.m3SurfaceContainerHigh, Configs.generals.alpha)
                radius: Appearance.rounding.extraLarge

                Column {
                    id: column

                    anchors.centerIn: parent
                    spacing: root.contentSpacing
                    width: Math.min(root.contentMaxWidth, Math.max(160, dialogHost.maxCardWidth - root.cardPaddingWidth), Math.max(Math.min(root.contentMinWidth, Math.max(160, dialogHost.maxCardWidth - root.cardPaddingWidth)), rowButtons.implicitWidth))
                    Keys.onBacktabPressed: tabNav.previous()
                    Keys.onEscapePressed: root.rejected()
                    Keys.onTabPressed: tabNav.next()

                    Loader {
                        id: loaderHeader

                        active: true
                        asynchronous: true
                        sourceComponent: root.header
                        width: parent.width
                    }

                    Rectangle {
                        color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
                        implicitHeight: 1
                        implicitWidth: parent.width
                    }

                    Loader {
                        id: loaderBody

                        active: true
                        asynchronous: true
                        sourceComponent: root.body
                        width: parent.width
                    }

                    Rectangle {
                        color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
                        implicitHeight: 1
                        implicitWidth: parent.width
                    }

                    Row {
                        id: rowButtons

                        anchors.right: parent.right
                        spacing: Appearance.spacing.small

                        ExtendedFloatingButton {
                            readonly property real contentWidthHint: 80

                            implicitHeight: 40
                            implicitWidth: Math.max(80, contentWidthHint)
                            shape: "round"
                            text: root.rejectedText
                            variant: "text"
                            onClicked: root.rejected()
                        }

                        ExtendedFloatingButton {
                            id: acceptButton

                            implicitHeight: 40
                            shape: "round"
                            text: root.acceptedText
                            variant: "filled"
                            onClicked: root.accepted()
                        }
                    }
                }
            }
        }
    }
}
