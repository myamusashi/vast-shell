pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services.Hyprland
import qs.Services.Notifications
import qs.Services.Theme

Scope {

    IpcHandler {

        function open(header: string, description: string, icon: string, duration: int): void {
            ToastService.show(description, header, icon, duration);
        }

        target: "toast"
    }

    LazyLoader {
        activeAsync: ToastService.model.count > 0
        component: PanelWindow {
            id: panelWindow

            readonly property int screenHeight: screen ? screen.height : 720
            readonly property int screenWidth: screen ? screen.width : 1280

            WlrLayershell.layer: HyprlandService.focusedWsHasFullscreen ? WlrLayer.Background : WlrLayer.Overlay
            anchors.bottom: true
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitHeight: Math.max(160, Math.min(720, Math.floor(screenHeight - Configs.bar.barHeight - Configs.generals.outerBorderSize - Appearance.margin.large * 2)))
            implicitWidth: Math.min(320, Math.max(220, Math.floor(screenWidth - Appearance.margin.large * 2)))
            margins.bottom: Appearance.margin.large // qmllint disable
            mask: Region {}
            screen: FocusedMonitorState.hasPrimaryMonitor ? FocusedMonitorState.targetScreen : null
            HyprlandWindow.visibleMask: Region {
                item: toastRegion
            }
            BackgroundEffect.blurRegion: Region {
                item: toastRegion
            }

            Item {
                id: toastRegion

                height: Math.ceil(Math.min(parent.height, toastListView.contentHeight))

                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                }
            }

            ListView {
                id: toastListView

                anchors.fill: parent
                cacheBuffer: Math.ceil(height)
                interactive: false
                model: ToastService.model
                spacing: Appearance.spacing.small
                verticalLayoutDirection: ListView.BottomToTop
                add: Transition {

                    NAnim {
                        duration: Appearance.animations.durations.emphasizedDecel
                        easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                        from: 0
                        property: "opacity"
                        to: 1
                    }

                    NAnim {
                        duration: Appearance.animations.durations.emphasizedDecel
                        easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                        from: 20
                        property: "y"
                    }
                }
                delegate: ToastDelegate {
                    implicitWidth: toastListView.width
                }
                displaced: Transition {

                    NAnim {
                        duration: Appearance.animations.durations.small
                        properties: "x,y"
                    }
                }
                remove: Transition {

                    NAnim {
                        duration: Appearance.animations.durations.emphasizedAccel
                        easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
                        property: "opacity"
                        to: 0
                    }
                }
            }
        }
    }

    component ToastDelegate: WrapperRectangle {
        id: root

        required property string description
        required property int    duration
        required property string header
        required property string icon
        required property int    index

        color: GlobalStates.drawerColors
        margin: Configs.generals.enableOuterBorder ? Configs.generals.outerBorderSize + Appearance.margin.small : Appearance.margin.small
        radius: Appearance.rounding.large

        RowLayout {
            id: rowLayout

            spacing: Appearance.spacing.small

            IconImage {
                Layout.alignment: Qt.AlignVCenter
                backer.cache: true
                implicitSize: 32
                source: Quickshell.iconPath(root.icon, "image-missing")
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    maximumLineCount: 1
                    text: root.header
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    maximumLineCount: 3
                    text: root.description
                    wrapMode: Text.Wrap
                }
            }
        }

        Timer {
            interval: root.duration
            running: true
            onTriggered: ToastService.model.remove(root.index)
        }
    }
}
