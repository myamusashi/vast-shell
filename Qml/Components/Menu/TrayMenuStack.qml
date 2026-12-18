pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Services.Bar

Drawer {
    id: root

    property var  activeMenu: null
    property real maxHeight: BarPanelSizing.trayMenuMaxHeight
    property bool menuMapped: false
    property real menuWidth: BarPanelSizing.trayMenuWidth

    signal        entered
    signal        entryActivated(var entry)
    signal        exited

    function      syncMenu(): void {
        if (root.open && root.activeMenu !== null && loader.item)
            loader.item.openMenu(root.activeMenu); // qmllint disable missing-property
    }

    onActiveMenuChanged: root.syncMenu()
    onOpenChanged: {
        if (open)
            root.syncMenu();
    }
    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: Math.min(loader.item?.contentHeight ?? 0, maxHeight) // qmllint disable
    edge: Qt.TopEdge
    filletRadius: 40
    length: menuWidth

    Loader {
        id: loader

        active: root.open || root.menuMapped || root.visible
        anchors.fill: parent
        onLoaded: root.syncMenu()
        sourceComponent: TrayMenuContent {
            activeMenu: root.activeMenu
            anchors.fill: parent
            maxHeight: root.maxHeight
            onEntered: root.entered()
            onEntryActivated: entry => root.entryActivated(entry)
            onExited: root.exited()
        }
    }
}
