import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Modules.Drawers.Bar
import qs.Modules.Drawers.BottomDrawers
import qs.Modules.Drawers.Clipboard
import qs.Modules.Drawers.Dashboard
import qs.Modules.Drawers.Notifications
import qs.Modules.Drawers.Osd
import qs.Modules.Drawers.QuickSettings
import qs.Modules.Drawers.RightDrawers
import qs.Services.Bar

Variants {
    model: Quickshell.screens
    delegate: PanelWindow {
        id: panelWindow

        required property ShellScreen modelData

        readonly property bool        barOpen: barAutoHide.barEffectiveOpen
        readonly property bool        dockVisible: FocusedMonitorState.isOnFocusedMonitor(modelData.name) && Configs.dock.enabled
        readonly property bool        isFocusedMonitor: FocusedMonitorState.isOnFocusedMonitor(modelData.name)
        readonly property bool        isKeyboardFocusMonitor: modelData.name === FocusedMonitorState.targetMonitorName
        readonly property bool        needFocusKeyboard: {
            if (GlobalStates.keyboardFocusOwner === "inlineReply") {
                const owner = GlobalStates.inlineReplyOwner;
                return owner !== null && owner.QsWindow?.window === panelWindow;
            }
            if (!isKeyboardFocusMonitor)
                return false;
            if (GlobalStates.keyboardFocusOwner === "session" && rightDrawers.sessionConfirmDialogOpen)
                return false;
            return GlobalStates.hasKeyboardFocusOwner;
        }

        property bool                 yieldKeyboardFocus: false

        function                      reclaimKeyboardFocus(): void {
            yieldKeyboardFocus = true;
            Qt.callLater(() => {
                yieldKeyboardFocus = false;
            });
        }

        color: "transparent"
        WlrLayershell.keyboardFocus: needFocusKeyboard && !yieldKeyboardFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: LayerNamespaces.drawers
        exclusionMode: ExclusionMode.Ignore
        screen: modelData
        mask: maskInstances
        BackgroundEffect.blurRegion: Configs.generals.transparent ? blurMaskInstances : null
        HyprlandWindow.visibleMask: visibleMaskInstances

        Region {
            id: blurMaskInstances

            regions: blurMaskRegions.instances
        }

        Region {
            id: maskInstances

            regions: maskRegions.instances
        }

        Region {
            id: visibleMaskInstances

            regions: visibleMaskRegions.instances
        }

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        Variants {
            id: blurMaskRegions

            model: screenBorder.collectBlurMaskItems()
            delegate: Region {
                required property Item modelData

                intersection: Intersection.Combine
                item: modelData.visible ? modelData : null
            }
        }

        Variants {
            id: maskRegions

            model: screenBorder.collectMaskItems()
            delegate: Region {
                required property Item modelData

                intersection: Intersection.Combine
                item: modelData.visible ? modelData : null
            }
        }

        Variants {
            id: visibleMaskRegions

            model: screenBorder.collectVisibleMaskItems()
            delegate: Region {
                required property Item modelData

                intersection: Intersection.Combine
                item: modelData.visible ? modelData : null
            }
        }

        BarAutoHideState {
            id: barAutoHide

            barHovered: bar.pointerHovered || topNotch.pointerHovered || GlobalStates.isBarDropHovered
            keepOpen: GlobalStates.isDashboardOpen || GlobalStates.isNotificationCenterOpen || topNotch.panelExpanded || Object.keys(screenBorder.externalShadowCutouts).length > 0
            monitor: panelWindow.modelData
            onFocusedMonitor: panelWindow.isFocusedMonitor
        }

        ScreenBorder {
            id: screenBorder

            barHeight: Configs.bar.barHeight
            dockHeight: panelWindow.dockVisible ? Configs.dock.dockHeight : 0
            color: GlobalStates.drawerColors
            enableOuterBorder: GlobalStates.isLockscreenOpen ? 0 : Configs.generals.enableOuterBorder
            isAutoHideBar: Configs.bar.autoHideBar
            isBarOpen: panelWindow.barOpen
            isCompactNotch: Configs.bar.compactNotch
            isDockVisible: panelWindow.dockVisible
            isFocusedMonitor: panelWindow.isFocusedMonitor
            outerBorderSize: Configs.generals.outerBorderSize
            window: panelWindow.modelData
            visible: !GlobalStates.isLockscreenOpen

            ClipboardDrawer {
                id: clipboardDrawer
            }

            Dashboard {
                id: dashboardDrawer
            }

            QuickSettings {
                border: screenBorder
                keyboardFocusMonitor: panelWindow.isKeyboardFocusMonitor
                monitor: panelWindow.modelData
                onFocusedMonitor: panelWindow.isFocusedMonitor
            }

            BrightnessOsd {
                id: brightnessOsdDrawer
            }

            KeylockOsd {
                id: osdDrawer
            }

            RightDrawers {
                id: rightDrawers

                border: screenBorder
                onKeyboardFocusReclaimRequested: {
                    if (panelWindow.needFocusKeyboard)
                        panelWindow.reclaimKeyboardFocus();
                }
            }

            Notifications {
                id: notificationsDrawer
            }

            NotificationCenter {
                id: notificationCenterDrawer
            }

            BarHoverSensor {
                id: barHoverSensor

                notchWidth: topNotch.lastBarWidth
                onFocusedMonitor: panelWindow.isFocusedMonitor
                onSensorHoveredChanged: hovered => barAutoHide.setSensorHovered(hovered)
            }

            TopNotch {
                id: topNotch

                barHeight: Configs.bar.barHeight
                barOpen: panelWindow.barOpen
                border: screenBorder
                monitor: panelWindow.modelData
            }

            BottomDrawers {
                id: bottomDrawers

                border: screenBorder
                parentWindow: panelWindow
            }
        }

        Bar {
            id: bar

            border: screenBorder
            open: panelWindow.barOpen
        }
    }
}
