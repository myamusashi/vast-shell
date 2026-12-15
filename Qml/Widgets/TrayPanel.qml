pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils

LazyLoader {
    id: root

    required property var         trayRoot
    required property ShellScreen screen

    activeAsync: root.trayRoot.menuMapped
    component: PanelWindow {
        id: panelWindow

        readonly property var shadowCutouts: {
            if (!menuHost.visible || !menuSurface.visible || menuSurface.snappedDepth <= 0)
                return [];
            const surfaceX  = menuHost.x + menuSurface.x;
            const surfaceY  = menuHost.y + menuSurface.y;
            const bodyStart = surfaceX + menuSurface.bodyInsetX;
            const bodyEnd   = bodyStart + menuSurface.snappedLength;
            const cutouts   = [
                {
                    edge: Qt.TopEdge,
                    start: Math.floor(bodyStart - menuSurface.activeAttachedFillet),
                    end: Math.ceil(menuHost.touchesRight ? (bodyEnd + 1) : bodyEnd)
                }
            ];
            if (menuHost.touchesRight) {
                cutouts.push({
                    edge: Qt.RightEdge,
                    start: Math.floor(surfaceY - 1),
                    end: Math.ceil(surfaceY + menuSurface.snappedDepth + menuSurface.activeFillet)
                });
            }
            return cutouts;
        }

        BackgroundEffect.blurRegion: Configs.generals.transparent ? regionBlur : null
        HyprlandWindow.visibleMask: Region {
            item: root.trayRoot.menuMapped ? menuSurface.shadowItem : null
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: LayerNamespaces.drawers
        aboveWindows: false
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        screen: root.screen
        Component.onCompleted: {
            menuHost.armXAnimation();
            root.trayRoot.screenBorder.setExternalShadowCutouts("trayMenu", shadowCutouts);
        }
        Component.onDestruction: root.trayRoot.screenBorder.setExternalShadowCutouts("trayMenu", [])
        onShadowCutoutsChanged: root.trayRoot.screenBorder.setExternalShadowCutouts("trayMenu", shadowCutouts)
        onWidthChanged: menuHost.armXAnimation()
        mask: Region {
            item: root.trayRoot.menuMapped ? menuSurface : null
        }

        Region {
            id: regionBlur

            item: root.trayRoot.menuMapped && menuSurface.visible ? menuSurface.bodyItem : null
        }

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        margins { // qmllint disable
            right: Configs.generals.enableOuterBorder ? Math.round(Configs.generals.outerBorderSize) : 0
        }

        Item {
            id: menuHost

            readonly property real maxX: screenWidth - menuSurface.width - root.trayRoot.shadowPadding
            readonly property real maxY: screenHeight - menuSurface.height - root.trayRoot.shadowPadding
            readonly property real screenHeight: root.screen ? root.screen.height : panelWindow.height
            readonly property real screenWidth: root.screen ? root.screen.width - (Configs.generals.enableOuterBorder ? Configs.generals.outerBorderSize : 0) : panelWindow.width
            readonly property bool touchesRight: (x + menuSurface.x + menuSurface.bodyInsetX + menuSurface.snappedLength) >= screenWidth - 1

            property real          animatedX: Math.max(root.trayRoot.shadowPadding, Math.min(root.trayRoot.menuX - root.trayRoot.shadowPadding - menuSurface.bodyInsetX, maxX))
            property bool          animateX: false

            function               armXAnimation(): void {
                if (animateX || menuSurface.width <= 0 || panelWindow.width < screenWidth - 1)
                    return;
                Qt.callLater(() => {
                    if (panelWindow.width >= menuHost.screenWidth - 1 && root.trayRoot.menuMapped)
                        menuHost.animateX = true;
                });
            }

            height: menuSurface.height + root.trayRoot.shadowPadding * 2
            visible: panelWindow.width >= screenWidth - 1 && panelWindow.height > 0
            width: menuSurface.width + root.trayRoot.shadowPadding * 2
            x: Math.round(animatedX)
            y: Math.round(Math.min(root.trayRoot.barBottom - root.trayRoot.shadowPadding, maxY))
            Behavior on animatedX {
                enabled: menuHost.animateX && root.trayRoot.menuMapped

                NAnim {
                    duration: Appearance.animations.durations.expressiveDefaultSpatial
                    easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                }
            }

            TrayMenuStack {
                id: menuSurface

                activeMenu: root.trayRoot.activeMenu
                attachedToShadowedBorder: root.trayRoot.screenBorder.topThickness > 0
                endAttachedToShadowedBorder: menuHost.touchesRight && root.trayRoot.screenBorder.rightThickness > 0
                maxHeight: Math.min(500, Math.max(180, Math.floor(menuHost.screenHeight - root.trayRoot.barBottom - root.trayRoot.shadowPadding * 2 - 16)))
                menuMapped: root.trayRoot.menuMapped
                open: root.trayRoot.menuShowing
                x: root.trayRoot.shadowPadding
                y: root.trayRoot.shadowPadding
                onEntered: root.trayRoot.onMenuEntered()
                onEntryActivated: root.trayRoot.closeMenu()
                onExited: root.trayRoot.onMenuExited()
            }
        }
    }
}
