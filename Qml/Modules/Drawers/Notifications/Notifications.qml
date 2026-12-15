pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

import "Components"

Drawer {
    id: root

    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: open ? Math.round(Math.min((notifListLoader.item?.contentHeight ?? 0) + 30, Math.min(520, Math.max(180, (parentHoleHeight - filletRadius) * 0.55)))) : 0 // qmllint disable
    edge: Qt.TopEdge
    filletRadius: 40
    length: Math.round(Math.min(380, Math.max(Math.min(300, Math.max(0, parentHoleWidth - filletRadius)), parentHoleWidth * 0.24)))
    open: onFocusedMonitor && Notifs.popups.length > 0

    Loader {
        id: notifListLoader

        active: root.onFocusedMonitor && (root.open || root.visible)
        anchors.fill: parent
        asynchronous: false
        sourceComponent: ListView {
            id: notifListView

            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: Math.max(0, height)
            clip: true
            spacing: Appearance.spacing.small
            delegate: Wrapper {
                required property int index
                required property var modelData

                isPopup: true
                notif: modelData
            }
            model: ScriptModel {
                values: [...Notifs.popups]
            }
        }
    }
}
