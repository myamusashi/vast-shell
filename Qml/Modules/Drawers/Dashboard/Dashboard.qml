pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Bar

Drawer {
    id: container

    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: BarPanelSizing.dashboardHeight(parentHoleHeight - filletRadius - 12)
    edge: Qt.TopEdge
    filletRadius: 40
    length: BarPanelSizing.dashboardWidth(parentHoleWidth, parentHoleWidth - filletRadius)
    open: !Configs.bar.compactNotch && onFocusedMonitor && GlobalStates.isDashboardOpen
    onOpenChanged: {
        if (!open && !Configs.bar.compactNotch) {
            GlobalStates.isEditTodoListOpen = false;
            GlobalStates.isAddTodoListOpen  = false;
        }
    }

    Loader {
        id: contentLoader

        active: !Configs.bar.compactNotch && container.onFocusedMonitor && (container.open || container.visible)
        anchors.fill: parent
        asynchronous: true
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
        sourceComponent: DashboardContent {

            anchors {
                fill: parent
                margins: Appearance.margin.normal
            }

            compactCalendar: container.depth < 450
        }
    }
}
