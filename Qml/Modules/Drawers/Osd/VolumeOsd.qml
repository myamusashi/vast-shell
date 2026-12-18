pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Core.States
import qs.Components.Drawer
import qs.Services.Audio

Drawer {
    id: root

    required property Drawer session

    readonly property bool   shown: FocusedMonitorState.isOnFocusedMonitor(panelWindow.modelData.name) && GlobalStates.isOSDVisible("volume") // qmllint disable

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: {
        const rawDepth = 60 + (VolumeService.openPerAppVolume && loader.item ? loader.item.perAppWidth + VolumeService.itemSpacing : 0); // qmllint disable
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
        sourceComponent: VolumeOsdContent {
            controller: VolumeService
            linkTracker: VolumeService.linkTracker
        }
        onActiveChanged: {
            if (!active)
                VolumeService.openPerAppVolume = false;
        }
    }
}
