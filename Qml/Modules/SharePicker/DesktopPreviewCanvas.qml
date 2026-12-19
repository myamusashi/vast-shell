pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Services
import qs.Services.Capture
import qs.Services.Theme

Item {
    id: root

    required property bool captureEnabled
    required property real monitorHeight
    required property real monitorWidth
    required property real monitorX
    required property real monitorY
    required property var  toplevels

    readonly property var  layoutState: SharePickerService.computeDesktopLayout(root.toplevels, root.monitorX, root.monitorY, root.monitorWidth, root.monitorHeight)
    readonly property var  visibleToplevels: layoutState.items.map(entry => entry.toplevel)

    clip: true

    Image {
        anchors.fill: parent
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectCrop
        source: SharePickerService.wallpaperUrl
        sourceSize: Qt.size(640, 360)
        visible: SharePickerService.wallpaperUrl !== ""
    }

    Item {
        id: tileContainer

        anchors.fill: parent
        clip: true

        Repeater {
            model: ScriptModel {
                objectProp: "address"
                values: root.visibleToplevels
            }
            delegate: Item {
                id: miniTile

                required property int      index
                required property var      modelData

                readonly property var      desktopEntry: DockService.entryForToplevel(modelData)
                readonly property var      ipcData: modelData?.lastIpcObject ?? null
                readonly property real     localHeight: ipcData?.size ? ipcData.size[1] : root.layoutState.spanHeight
                readonly property real     localWidth: ipcData?.size ? ipcData.size[0] : root.layoutState.spanWidth
                readonly property real     localX: ipcData?.at ? (ipcData.at[0] - root.monitorX - root.layoutState.originX) : 0
                readonly property real     localY: ipcData?.at ? (ipcData.at[1] - root.monitorY - root.layoutState.originY) : 0
                readonly property Toplevel waylandHandle: modelData?.wayland ?? null // qmllint disable

                clip: true
                height: Math.max(16, Math.round((localHeight / root.layoutState.spanHeight) * tileContainer.height))
                width: Math.max(20, Math.round((localWidth / root.layoutState.spanWidth) * tileContainer.width))
                x: Math.round((localX / root.layoutState.spanWidth) * tileContainer.width)
                y: Math.round((localY / root.layoutState.spanHeight) * tileContainer.height)

                ScreencopyView {
                    id: tileScreencopy

                    anchors.centerIn: parent
                    captureSource: root.captureEnabled ? miniTile.waylandHandle : null
                    constraintSize: Qt.size(Math.max(1, miniTile.width), Math.max(1, miniTile.height))
                    height: implicitHeight
                    live: true
                    paintCursor: false
                    visible: hasContent
                    width: implicitWidth
                }

                StyledRect {
                    anchors.fill: parent
                    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.85)
                    border.width: 1
                    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.85)
                    radius: 4
                    visible: !tileScreencopy.hasContent

                    IconImage {
                        anchors.centerIn: parent
                        backer.cache: true
                        implicitSize: Math.max(12, Math.min(24, Math.round(Math.min(miniTile.width, miniTile.height) * 0.55)))
                        source: Quickshell.iconPath(miniTile.desktopEntry?.icon ?? "", "application-x-executable")
                    }
                }
            }
        }
    }
}
