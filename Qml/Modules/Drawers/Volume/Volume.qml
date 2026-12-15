pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

Drawer {
    id: root

    required property Drawer session

    readonly property bool   shown: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && GlobalStates.isOSDVisible("volume") // qmllint disable

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: {
        const rawDepth = 60 + (Volume.openPerAppVolume && loader.item ? loader.item.perAppWidth + Volume.itemSpacing : 0); // qmllint disable
        const maxDepth = Math.max(60, Math.floor(parentHoleWidth - edgeOffset - 24));
        return Math.min(Math.round(rawDepth), maxDepth);
    }
    edge: Qt.RightEdge
    edgeOffset: session.visible ? session.width : 0
    filletRadius: 40
    length: Math.min(280, Math.max(180, Math.floor(parentHoleHeight - filletRadius * 2)))
    open: shown

    Loader {
        id: loader

        active: root.visible
        anchors.fill: parent
        asynchronous: true
        sourceComponent: Content {
            controller: Volume
            linkTracker: Volume.linkTracker
        }
        onActiveChanged: {
            if (!active)
                Volume.openPerAppVolume = false;
        }
    }
}
