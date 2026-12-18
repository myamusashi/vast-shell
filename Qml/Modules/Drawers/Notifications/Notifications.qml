pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Bar

Drawer {
    id: root

    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: open ? BarPanelSizing.notificationPopupHeight(notifListLoader.item?.contentHeight ?? 0, Math.max(180, (parentHoleHeight - filletRadius) * 0.55), 30, 0) : 0 // qmllint disable
    edge: Qt.TopEdge
    filletRadius: 40
    length: BarPanelSizing.notificationPopupWidth(parentHoleWidth, parentHoleWidth - filletRadius)
    open: !Configs.bar.compactNotch && onFocusedMonitor && Notifs.popups.length > 0

    Loader {
        id: notifListLoader

        active: !Configs.bar.compactNotch && root.onFocusedMonitor && (root.open || root.visible)
        anchors.fill: parent
        asynchronous: false
        sourceComponent: NotificationPopupList {
            anchors.fill: parent
        }
    }
}
