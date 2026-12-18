pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Components.Drawer
import qs.Modules.Drawers.BottomDrawers.Dock
import qs.Modules.Drawers.BottomDrawers.Launcher
import qs.Modules.Drawers.BottomDrawers.WallpaperSelector
import qs.Services.Wallpaper

Item {
    id: root

    required property ScreenBorder border

    readonly property real         availableHeight: Math.max(0, parentHoleHeight - reservedHeight)
    readonly property real         baseDockLength: Math.round(DockService.contentLength(maxContentWidth))
    readonly property list<Item>   blurMaskItems: [dockBlurMask, panelBlurMask]
    readonly property var          borderShadowCutouts: {
        if (snappedTotalDepth <= 0)
            return [];

        const hasDock    = snappedDockDepth > 0 && snappedDockLength > 0;
        const baseLength = hasDock ? snappedDockLength : snappedPanelLength;
        const baseDepth  = hasDock ? snappedDockDepth : snappedPanelDepth;
        if (baseLength <= 0 || baseDepth <= 0)
            return [];

        const baseFillet = Math.min(filletRadius, baseDepth * 0.5);
        const centerX    = x + width * 0.5;
        return [
            {
                edge: Qt.BottomEdge,
                start: Math.floor(centerX - baseLength * 0.5 - baseFillet),
                end: Math.ceil(centerX + baseLength * 0.5 + baseFillet)
            }
        ];
    }
    readonly property real         cornerRadius: Appearance.rounding.normal
    readonly property real         filletRadius: Appearance.rounding.normal
    readonly property int          halfDuration: Math.round(totalDuration / 2)
    readonly property bool         isDockMergedToPanel: isDockVisible && baseDockLength <= targetPanelLength
    readonly property bool         isDockVisible: border.isDockVisible
    readonly property bool         isFocusedMonitor: border.isFocusedMonitor
    readonly property bool         isLauncherActive: GlobalStates.activeDrawer === "launcher"
    readonly property bool         isLauncherPanel: isLauncherActive || (!isPanelActive && lastPanel === "launcher")
    readonly property bool         isPanelActive: GlobalStates.activeDrawer !== ""
    readonly property bool         isTransitioning: openMergedTransition.running || openDirectTransition.running || closeMergedTransition.running || closeDirectTransition.running || switchTransition.running
    readonly property bool         isWallpaperActive: GlobalStates.activeDrawer === "wallpaperSwitcher"
    readonly property real         launcherDepth: Math.round(Math.min(availableHeight, Math.max(Math.min(availableHeight, 360), Math.min(580, availableHeight * 0.55))))
    readonly property real         launcherLength: clampEven(parentHoleWidth * 0.48, 560, Math.min(920, maxContentWidth))
    readonly property list<Item>   maskItems: [dockMask, panelMask]
    readonly property real         maxContentWidth: Math.max(0, Math.floor(parentHoleWidth - filletRadius * 2))
    readonly property real         parentBottomInset: parent?.bottomInset ?? 0 // qmllint disable missing-property
    readonly property real         parentHoleHeight: parent?.holeHeight ?? (parent ? parent.height : 0) // qmllint disable missing-property
    readonly property real         parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real         parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real         reservedHeight: isDockVisible ? Math.min(Configs.dock.dockHeight, Math.max(0, Math.floor(parentHoleHeight * 0.25))) : 0
    readonly property real         shadowExtent: (shadowBlur > 0 && shadowColor.a > 0) ? shadowBlur : 0
    readonly property real         shadowGuardPadding: 2
    readonly property real         shadowQuadExtent: shadowExtent > 0 ? Math.ceil(shadowExtent) + shadowGuardPadding : 0
    readonly property bool         shouldOpenPanel: isFocusedMonitor && isPanelActive
    readonly property real         snappedDockDepth: Math.max(0, Math.round(animatedDockDepth))
    readonly property real         snappedDockLength: Math.max(0, Math.round(animatedDockLength))
    readonly property real         snappedMaxLength: Math.max(snappedDockLength, snappedPanelLength)
    readonly property real         snappedPanelDepth: Math.max(0, Math.round(animatedPanelDepth))
    readonly property real         snappedPanelLength: Math.max(0, Math.round(animatedPanelLength))
    readonly property real         snappedTotalDepth: snappedDockDepth + snappedPanelDepth
    readonly property real         stepFilletRadius: Appearance.rounding.normal
    readonly property real         targetPanelDepth: isLauncherPanel ? launcherDepth : wallpaperDepth
    readonly property real         targetPanelLength: isLauncherPanel ? launcherLength : wallpaperLength
    readonly property int          totalDuration: Appearance.animations.durations.expressiveDefaultSpatial
    readonly property list<Item>   visibleMaskItems: [dockVisibleMask, panelVisibleMask]
    readonly property real         wallpaperDepth: Math.round(Math.min(availableHeight, Math.max(Math.min(availableHeight, 300), Math.min(440, availableHeight * 0.38))))
    readonly property real         wallpaperLength: clampEven(parentHoleWidth * 0.65, 680, Math.min(1200, maxContentWidth))

    property real                  animatedDockDepth: reservedHeight
    property real                  animatedDockLength: baseDockLength
    property real                  animatedPanelDepth: 0
    property real                  animatedPanelLength: targetPanelLength
    property string                lastPanel: "launcher"
    property var                   parentWindow: null
    property real                  shadowBlur: border.shadowBlur
    property color                 shadowColor: border.shadowColor
    property real                  shadowSolidity: border.shadowSolidity

    function                       centeredScreenX(itemWidth: real): real {
        return Math.round(parentLeftInset + (parentHoleWidth - itemWidth) / 2);
    }

    function                       clampEven(val: real, minVal: real, maxVal: real): int {
        const clamped = Math.round(Math.max(Math.min(minVal, maxVal), Math.min(maxVal, val)));
        return clamped > 1 ? (clamped & ~1) : Math.max(0, clamped);
    }

    function                       consumeLauncherDeepLink(): void {
        const deepLink = GlobalStates.launcherQuery;

        if (deepLink === "")
            return;

        LauncherService.query      = deepLink;
        GlobalStates.launcherQuery = "";
    }

    function                       dockLengthFor(panelWidth: real): real {
        return (isDockVisible && baseDockLength <= panelWidth) ? panelWidth : baseDockLength;
    }

    function                       syncReservedSpace(): void {
        if (!root.isFocusedMonitor)
            return;

        DockService.setReservedBottomSpace(root.reservedHeight);
    }

    height: snappedTotalDepth
    state: !shouldOpenPanel ? "closed" : (isLauncherPanel ? "launcher" : "wallpaper")
    visible: snappedTotalDepth > 0
    width: snappedMaxLength + filletRadius * 2
    x: centeredScreenX(width)
    y: Math.round(parent.height - parentBottomInset - height)
    states: [
        State {
            name: "closed"

            PropertyChanges {
                root.animatedDockLength: root.baseDockLength
                root.animatedPanelDepth: 0
                root.animatedPanelLength: root.targetPanelLength
            }
        },
        State {
            name: "launcher"

            PropertyChanges {
                root.animatedDockLength: root.dockLengthFor(root.launcherLength)
                root.animatedPanelDepth: root.launcherDepth
                root.animatedPanelLength: root.launcherLength
            }
        },
        State {
            name: "wallpaper"

            PropertyChanges {
                root.animatedDockLength: root.dockLengthFor(root.wallpaperLength)
                root.animatedPanelDepth: root.wallpaperDepth
                root.animatedPanelLength: root.wallpaperLength
            }
        }
    ]
    transitions: [
        Transition {
            id: openMergedTransition

            enabled: root.isDockMergedToPanel
            from: "closed"
            to: "launcher,wallpaper"

            SequentialAnimation {

                PropertyAction {
                    property: "animatedPanelLength"
                    target: root
                }

                SpatialAnim {
                    duration: root.halfDuration
                    property: "animatedDockLength"
                    target: root
                }

                SpatialAnim {
                    duration: root.halfDuration
                    property: "animatedPanelDepth"
                    target: root
                }
            }
        },
        Transition {
            id: openDirectTransition

            enabled: !root.isDockMergedToPanel
            from: "closed"
            to: "launcher,wallpaper"

            ParallelAnimation {

                PropertyAction {
                    property: "animatedPanelLength"
                    target: root
                }

                SpatialAnim {
                    properties: "animatedDockLength,animatedPanelDepth"
                    target: root
                }
            }
        },
        Transition {
            id: closeMergedTransition

            enabled: root.isDockMergedToPanel
            from: "launcher,wallpaper"
            to: "closed"

            SequentialAnimation {

                SpatialAnim {
                    duration: root.halfDuration
                    property: "animatedPanelDepth"
                    target: root
                }

                SpatialAnim {
                    duration: root.halfDuration
                    property: "animatedDockLength"
                    target: root
                }
            }
        },
        Transition {
            id: closeDirectTransition

            enabled: !root.isDockMergedToPanel
            from: "launcher,wallpaper"
            to: "closed"

            SpatialAnim {
                properties: "animatedDockLength,animatedPanelDepth"
                target: root
            }
        },
        Transition {
            id: switchTransition

            from: "launcher,wallpaper"
            to: "launcher,wallpaper"

            SpatialAnim {
                properties: "animatedDockLength,animatedPanelLength,animatedPanelDepth"
                target: root
            }
        }
    ]
    Behavior on animatedDockDepth {
        SpatialAnim {}
    }
    Behavior on animatedDockLength {
        enabled: !root.isTransitioning

        SpatialAnim {}
    }
    Component.onCompleted: {
        root.syncReservedSpace();
        WallpaperService.requestThumbnailChecks();
    }
    onIsFocusedMonitorChanged: syncReservedSpace()
    onIsLauncherActiveChanged: {
        if (!isLauncherActive) {
            if (isFocusedMonitor) {
                LauncherService.reset();
                GlobalStates.requestGc();
            }
            return;
        }

        lastPanel = "launcher";

        if (!isFocusedMonitor)
            return;

        LauncherService.reset();
        consumeLauncherDeepLink();
    }
    onIsWallpaperActiveChanged: {
        if (!isWallpaperActive) {
            if (isFocusedMonitor) {
                GlobalStates.previewWallpaper = "";
                GlobalStates.requestGc();
            }
            return;
        }

        lastPanel = "wallpaper";

        if (!isFocusedMonitor)
            return;

        WallpaperService.wallpaperType = MediaKindUtils.isVideo(Paths.currentWallpaper) ? 1 : 0;
    }
    onReservedHeightChanged: syncReservedSpace()

    Connections {

        function onIsLauncherQueryChanged() {
            if (!root.isLauncherActive || !root.isFocusedMonitor)
                return;

            root.consumeLauncherDeepLink();
        }

        target: GlobalStates
    }

    BottomDrawerShape {
        borderOverlap: 1
        color: GlobalStates.drawerColors
        cornerRadius: root.cornerRadius
        dockDepth: root.snappedDockDepth
        dockLength: root.snappedDockLength
        filletRadius: root.filletRadius
        hasBottomBorderShadow: root.parentBottomInset > 0 ? 1.0 : 0.0
        height: root.height + root.shadowQuadExtent
        panelDepth: root.snappedPanelDepth
        panelLength: root.snappedPanelLength
        shadowBlur: root.shadowExtent
        shadowColor: root.shadowColor
        shadowSolidity: root.shadowSolidity
        stepFilletRadius: root.stepFilletRadius
        width: root.width + root.shadowQuadExtent * 2
        x: -root.shadowQuadExtent
        y: -root.shadowQuadExtent
    }

    Item {
        id: dockBlurMask

        height: root.snappedDockDepth
        visible: root.snappedDockDepth > 0
        width: root.snappedDockLength
        x: Math.round((root.width - width) / 2)
        y: root.height - height
    }

    Item {
        id: dockMask

        height: root.snappedDockDepth
        visible: root.snappedDockDepth > 0
        width: root.snappedDockLength + root.filletRadius * 2
        x: Math.round((root.width - width) / 2)
        y: root.height - height
    }

    Item {
        id: dockVisibleMask

        height: dockMask.height + root.shadowQuadExtent
        visible: dockMask.visible
        width: dockMask.width + root.shadowQuadExtent * 2
        x: dockMask.x - root.shadowQuadExtent
        y: dockMask.y - root.shadowQuadExtent
    }

    Item {
        id: panelBlurMask

        height: root.snappedPanelDepth
        visible: root.snappedPanelDepth > 0
        width: root.snappedPanelLength
        x: Math.round((root.width - width) / 2)
        y: root.height - root.snappedDockDepth - height
    }

    Item {
        id: panelMask

        readonly property real filletPadding: root.snappedDockDepth <= 0 ? root.filletRadius * 2 : Math.max(0, Math.min(root.stepFilletRadius * 2, root.snappedDockLength - root.snappedPanelLength))

        height: root.snappedPanelDepth
        visible: root.snappedPanelDepth > 0
        width: root.snappedPanelLength + filletPadding
        x: Math.round((root.width - width) / 2)
        y: root.height - root.snappedDockDepth - height
    }

    Item {
        id: panelVisibleMask

        readonly property real bottomShadowPadding: root.snappedPanelLength > root.snappedDockLength ? Math.min(root.shadowQuadExtent, root.snappedDockDepth) : 0

        height: panelMask.height + root.shadowQuadExtent + bottomShadowPadding
        visible: panelMask.visible
        width: panelMask.width + root.shadowQuadExtent * 2
        x: panelMask.x - root.shadowQuadExtent
        y: panelMask.y - root.shadowQuadExtent
    }

    Loader {
        active: root.isFocusedMonitor
        anchors.fill: parent
        asynchronous: true
        sourceComponent: Item {
            anchors.fill: parent

            Item {
                clip: true
                enabled: root.isDockVisible
                height: root.snappedDockDepth
                visible: root.snappedDockDepth > 0
                width: root.snappedDockLength
                x: Math.round((root.width - width) / 2)
                y: root.height - height

                DockRow {
                    parentWindow: root.parentWindow
                    screen: root.border.window
                }
            }

            Item {
                id: panelClip

                clip: true
                height: root.snappedPanelDepth
                visible: root.snappedPanelDepth > 0
                width: root.snappedPanelLength
                x: Math.round((root.width - width) / 2)
                y: root.height - root.snappedDockDepth - height

                Loader {
                    active: root.isLauncherActive || (root.snappedPanelDepth > 0 && root.lastPanel === "launcher")
                    asynchronous: true
                    enabled: root.isLauncherActive
                    height: root.launcherDepth
                    visible: active
                    width: root.launcherLength
                    x: root.centeredScreenX(width) - root.x - panelClip.x
                    y: 0
                    sourceComponent: Launcher {}
                }

                Item {
                    enabled: root.isWallpaperActive
                    height: root.wallpaperDepth
                    visible: root.isWallpaperActive
                    width: root.wallpaperLength
                    x: root.centeredScreenX(width) - root.x - panelClip.x
                    y: 0

                    WallpaperSelector {}
                }
            }
        }
    }

    component SpatialAnim: NAnim {
        duration: root.totalDuration
        easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
    }
}
