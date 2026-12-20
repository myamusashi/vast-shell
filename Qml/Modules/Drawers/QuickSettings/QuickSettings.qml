pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Core.States
import qs.Components.Drawer
import qs.Modules.Drawers.QuickSettings.Pages

Drawer {
    id: root

    readonly property bool onFocusedMonitor: FocusedMonitorState.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: Math.round(Math.max(Math.min(400, parentHoleWidth), Math.min(580, parentHoleWidth * 0.32)))
    edge: Qt.LeftEdge
    filletRadius: 40
    length: Math.round(Math.min(Math.max(0, parentHoleHeight - filletRadius * 2), Math.max(460, Math.min(880, parentHoleHeight * 0.85))))
    open: onFocusedMonitor && GlobalStates.isQuickSettingsOpen

    Loader {
        id: contentLoader

        active: root.onFocusedMonitor && (root.open || root.visible)
        anchors.fill: parent
        anchors.margins: Appearance.margin.normal
        asynchronous: true
        sourceComponent: Overview {}
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
    }
}
