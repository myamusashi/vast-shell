pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Core.Configs
import qs.Components.Base
import qs.Components.Button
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

        WlrLayershell.keyboardFocus: root.needKeyboardFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        screen: FocusedMonitorState.hasPrimaryMonitor ? FocusedMonitorState.targetScreen : null
        BackgroundEffect.blurRegion: Region {
            item: dialogCard
            radius: dialogCard.radius
        }
        HyprlandWindow.visibleMask: Region {
            item: panel.contentItem
        }
        color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.3)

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

        RippleMouseArea {
            anchors.fill: parent
            propagateComposedEvents: false
            onClicked: root.rejected()
        }

        StyledRect {
            id: dialogCard

            readonly property int maxCardHeight: Math.max(120, Math.floor(panel.height - 32))
            readonly property int maxCardWidth: Math.max(240, Math.floor(panel.width - 32))

            border.color: ColorsService.m3Colors.m3Outline
            border.width: 2
            clip: true
            color: ColorsService.overlayColor(ColorsService.m3Colors.m3SurfaceTint, ColorsService.m3Colors.m3SurfaceContainerHigh, Configs.generals.alpha)
            implicitHeight: Math.min(maxCardHeight, Math.ceil(column.height + root.cardPaddingHeight))
            implicitWidth: Math.min(maxCardWidth, Math.ceil(column.width + root.cardPaddingWidth))
            radius: Appearance.rounding.large
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)

            Column {
                id: column

                anchors.centerIn: parent
                spacing: root.contentSpacing
                width: Math.min(root.contentMaxWidth, Math.max(160, dialogCard.maxCardWidth - root.cardPaddingWidth), Math.max(Math.min(root.contentMinWidth, Math.max(160, dialogCard.maxCardWidth - root.cardPaddingWidth)), rowButtons.implicitWidth))
                Keys.onBacktabPressed: tabNav.previous()
                Keys.onTabPressed: tabNav.next()

                Loader {
                    id: loaderHeader

                    active: true
                    asynchronous: true
                    sourceComponent: root.header
                    width: parent.width
                }

                StyledRect {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    implicitHeight: 2
                    implicitWidth: parent.width
                }

                Loader {
                    id: loaderBody

                    active: true
                    asynchronous: true
                    sourceComponent: root.body
                    width: parent.width
                }

                StyledRect {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    implicitHeight: 2
                    implicitWidth: parent.width
                }

                Row {
                    id: rowButtons

                    anchors.right: parent.right
                    spacing: Appearance.spacing.normal

                    ExtendedFloatingButton {
                        backgroundRadius: Appearance.rounding.normal
                        color: "transparent"
                        implicitHeight: 40
                        implicitWidth: 80
                        text: root.rejectedText
                        onClicked: root.rejected()
                    }

                    ExtendedFloatingButton {
                        id: acceptButton

                        color: "transparent"
                        implicitHeight: 40
                        implicitWidth: 80
                        text: root.acceptedText
                        textColor: ColorsService.m3Colors.m3Primary
                        onClicked: root.accepted()
                    }
                }
            }
        }
    }
}
