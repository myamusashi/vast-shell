pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Drawer
import qs.Services.Theme

StyledRect {
    id: root
    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         horizontalPadding: Appearance.padding.small
    readonly property real         shadowPadding: root.screenBorder.shadowPadding
    readonly property real         slotSize: Math.min(20, Math.max(16, (parent ? parent.height : 24) - 4))

    property var                   activeMenu: null
    property int                   hoveredIndex: -1
    property bool                  iconHovered: false
    property bool                  menuHovered: false
    property bool                  menuMapped: false
    property bool                  menuShowing: false
    property real                  menuX: 0
    property var                   notchController: null

    function                       closeMenu(): void {
        closeT.stop();
        hideT.stop();
        if (!root.menuMapped)
            return;
        root.menuShowing = false;
        hideT.restart();
    }

    function                       finishClose(): void {
        closeT.stop();
        root.menuMapped = false;
        root.activeMenu = null;
    }

    function                       onMenuEntered(): void {
        root.menuHovered = true;
        closeT.stop();
        hideT.stop();
        if (root.menuMapped && !root.menuShowing && root.activeMenu !== null)
            root.menuShowing = true;
    }

    function                       onMenuExited(): void {
        root.menuHovered = false;
        root.scheduleClose();
    }

    function                       openMenuFor(item: var, iconItem: Item): void {
        if (root.notchController) {
            if (!item || !item.hasMenu) {
                root.notchController.leaveTrigger("tray");
                return;
            }
            root.notchController.enterTray(item.menu, iconItem);
            return;
        }
        closeT.stop();
        hideT.stop();
        if (!item || !item.hasMenu) {
            root.iconHovered = false;
            root.scheduleClose();
            return;
        }
        root.iconHovered = true;
        root.menuX       = Math.round(iconItem.mapToItem(null, 0, 0).x);
        root.activeMenu  = item.menu;
        root.menuMapped  = true;
        root.menuShowing = true;
    }

    function                       scheduleClose(): void {
        if (root.notchController) {
            root.notchController.leaveTrigger("tray");
            return;
        }
        if (!root.menuShowing || root.iconHovered || root.menuHovered)
            return;
        closeT.restart();
    }

    color: "transparent"
    implicitHeight: Math.min(24, parent ? parent.height : 24)
    implicitWidth: visible ? systemTrayRow.width + horizontalPadding * 2 : 0
    radius: 6
    visible: SystemTray.items.values.length > 0
    Behavior on implicitWidth {
        NAnim {}
    }

    Item {
        anchors.centerIn: parent
        height: root.slotSize
        width: systemTrayRow.width

        StyledRect {
            id: hoverHighlight

            color: ColorsService.m3Colors.m3Primary
            height: root.slotSize
            radius: 6
            visible: root.hoveredIndex >= 0 && root.hoveredIndex < trayRepeater.count
            width: root.slotSize
            x: root.hoveredIndex >= 0 ? root.hoveredIndex * (root.slotSize + systemTrayRow.spacing) : 0
            y: 0
            Behavior on x {
                enabled: hoverHighlight.visible

                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }
        }

        Row {
            id: systemTrayRow

            spacing: Appearance.spacing.small

            Repeater {
                id: trayRepeater

                model: ScriptModel {
                    objectProp: "id"
                    values: [...SystemTray.items.values]
                }
                delegate: Item {
                    id: delegateTray

                    required property int            index
                    required property SystemTrayItem modelData

                    readonly property bool           isHovered: root.hoveredIndex === index

                    height: root.slotSize
                    width: root.slotSize

                    TrayIcon {
                        anchors.centerIn: parent
                        darkStop: {
                            if (delegateTray.isHovered)
                                return ColorsService.isDarkMode ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnPrimaryContainer;
                            return ColorsService.isDarkMode ? ColorsService.m3Colors.m3SurfaceContainerLow : ColorsService.m3Colors.m3Primary;
                        }
                        height: Appearance.fonts.size.normal
                        iconName: delegateTray.modelData ? delegateTray.modelData.icon : ""
                        isHovered: delegateTray.isHovered
                        lightStop: {
                            if (delegateTray.isHovered)
                                return ColorsService.isDarkMode ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnPrimary;
                            return ColorsService.isDarkMode ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3PrimaryContainer;
                        }
                        monoColor: delegateTray.isHovered ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3Primary
                        width: Appearance.fonts.size.normal
                    }
                }
            }
        }

        MouseArea {
            id: trayMouseArea

            function updateHover(mouseX: real): void {
                const slot = root.slotSize + systemTrayRow.spacing;
                const idx  = Math.floor(mouseX / slot);
                if (idx < 0 || idx >= trayRepeater.count) {
                    root.hoveredIndex = -1;
                    root.iconHovered  = false;
                    root.scheduleClose();
                    return;
                }
                if (root.hoveredIndex !== idx) {
                    root.hoveredIndex = idx;
                    const delegate    = trayRepeater.itemAt(idx);
                    const item        = SystemTray.items.values[idx];
                    if (delegate && item)
                        root.openMenuFor(item, delegate);
                }
            }

            acceptedButtons: Qt.LeftButton | Qt.RightButton
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: mouse => {
                const slot = root.slotSize + systemTrayRow.spacing;
                const idx  = Math.floor(mouse.x / slot);
                if (idx < 0 || idx >= trayRepeater.count)
                    return;
                const item = SystemTray.items.values[idx];
                if (!item || mouse.button !== Qt.LeftButton)
                    return;
                if (item.hasMenu && item.onlyMenu)
                    return;
                item.activate();
            }
            onEntered: updateHover(mouseX)
            onExited: {
                root.hoveredIndex = -1;
                root.iconHovered  = false;
                root.scheduleClose();
            }
            onPositionChanged: mouse => updateHover(mouse.x)
        }
    }

    Timer {
        id: closeT

        interval: Appearance.animations.durations.normal
        onTriggered: {
            if (!root.iconHovered && !root.menuHovered)
                root.closeMenu();
        }
    }

    Timer {
        id: hideT

        interval: Appearance.animations.durations.expressiveDefaultSpatial
        onTriggered: root.finishClose()
    }

    TrayPanel {
        screen: root.monitor
        trayRoot: root
    }

    Tooltip {
        readonly property var hoveredItem: root.hoveredIndex >= 0 && root.hoveredIndex < trayRepeater.count ? SystemTray.items.values[root.hoveredIndex] : null

        anchorItem: hoveredItem && !hoveredItem.hasMenu ? trayRepeater.itemAt(root.hoveredIndex) : null
        text: {
            if (!hoveredItem || hoveredItem.hasMenu)
                return "";
            const title = hoveredItem.tooltipTitle || hoveredItem.title || hoveredItem.id || "";
            const desc  = hoveredItem.tooltipDescription || "";
            return desc && desc !== title ? `${title} — ${desc}` : title;
        }
    }
}
