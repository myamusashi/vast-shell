pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Bar

Drawer {
    id: root

    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: BarPanelSizing.notificationCenterHeight(parentHoleHeight - filletRadius - 12, 0.65)
    edge: Qt.TopEdge
    filletRadius: 40
    length: BarPanelSizing.notificationCenterWidth(parentHoleWidth, parentHoleWidth - filletRadius)
    open: !Configs.bar.compactNotch && onFocusedMonitor && GlobalStates.isNotificationCenterOpen

    Loader {
        id: contentLoader

        active: !Configs.bar.compactNotch && root.onFocusedMonitor && (root.open || root.visible)
        anchors.fill: parent
        asynchronous: true
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
        sourceComponent: NotificationCenterContent {

            anchors {
                fill: parent
                margins: Appearance.margin.normal
            }
        }
    }
}
