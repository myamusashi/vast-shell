pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Services.Wallpaper

Variants {
    model: (OverviewService.isFeatureEnabled && OverviewService.surfaceMapped) ? Quickshell.screens : []
    delegate: PanelWindow {
        id: panelWindow

        required property ShellScreen     modelData

        readonly property string          activeMoveTargetWorkspaceAddress: {
            if (panelWindow.dragTargetWorkspaceAddress !== "")
                return panelWindow.dragTargetWorkspaceAddress;
            return panelWindow.keyboardMoveTargetWorkspaceAddress;
        }
        readonly property HyprlandMonitor currentHyprMonitor: HyprlandService.monitorFor(panelWindow.modelData)
        readonly property string          effectiveWorkspaceAddress: {
            if (panelWindow.inputMode === "mouse" && panelWindow.draggedToplevel === null && panelWindow.lockedToplevel === null && panelWindow.hoveredWorkspaceAddress !== "")
                return panelWindow.hoveredWorkspaceAddress;
            return panelWindow.selectedWorkspaceAddress;
        }
        readonly property string          focusedCardWorkspaceAddress: OverviewService.workspaceAddressForCardIndex(panelWindow, panelWindow.focusedCardIndex)
        readonly property string          focusedCardWorkspaceLabel: OverviewService.workspaceLabelForCardIndex(panelWindow, panelWindow.focusedCardIndex)
        readonly property bool            hasUrgentWorkspace: {
            for (let i = 0; i < panelWindow.monitorWorkspaces.length; i++) {
                if (HyprlandService.isWorkspaceAddressUrgent(panelWindow.monitorWorkspaces[i].address))
                    return true;
            }
            const groups = Object.values(panelWindow.monitorToplevelsByWorkspace);
            for (let i = 0; i < groups.length; i++) {
                if (HyprlandService.hasUrgentToplevel(groups[i]))
                    return true;
            }
            return false;
        }
        readonly property bool            isTargetMonitor: OverviewService.isTargetMonitor(panelWindow.modelData.name)
        readonly property string          keyboardMoveTargetWorkspaceAddress: OverviewService.keyboardMoveTargetWorkspaceAddress(panelWindow)
        readonly property string          lockedSourceWorkspaceAddress: {
            if (panelWindow.lockedToplevel)
                return HyprlandService.toplevelWorkspaceAddress(panelWindow.lockedToplevel) || panelWindow.selectedWorkspaceAddress;
            return "";
        }
        readonly property string          lockedWindowAddress: panelWindow.lockedToplevel?.address ?? ""
        readonly property string          monitorActiveWorkspaceAddress: OverviewService.monitorActiveWorkspaceAddress(panelWindow.currentHyprMonitor, panelWindow.isTargetMonitor)
        readonly property real            monitorAspectRatio: panelWindow.monitorHeight > 0 ? panelWindow.monitorWidth / panelWindow.monitorHeight : (16.0 / 9.0)
        readonly property real            monitorHeight: {
            const monitor = panelWindow.currentHyprMonitor;
            if (monitor && monitor.width > 0 && monitor.height > 0)
                return Math.round((panelWindow.monitorSwapsDimensions ? monitor.width : monitor.height) / panelWindow.monitorScale);
            return panelWindow.modelData.height;
        }
        readonly property real            monitorScale: {
            const monitor = panelWindow.currentHyprMonitor;
            if (monitor && monitor.scale > 0)
                return monitor.scale;
            const fallbackScale = monitor?.lastIpcObject.scale;
            if (typeof fallbackScale === "number" && fallbackScale > 0)
                return fallbackScale;
            return 1.0;
        }
        readonly property bool            monitorSwapsDimensions: {
            const transform = panelWindow.currentHyprMonitor?.lastIpcObject.transform ?? 0;
            return transform === 1 || transform === 3 || transform === 5 || transform === 7;
        }
        readonly property var             monitorToplevelsByWorkspace: OverviewService.monitorToplevelsByWorkspace(panelWindow.modelData.name)
        readonly property real            monitorWidth: {
            const monitor = panelWindow.currentHyprMonitor;
            if (monitor && monitor.width > 0 && monitor.height > 0)
                return Math.round((panelWindow.monitorSwapsDimensions ? monitor.height : monitor.width) / panelWindow.monitorScale);
            return panelWindow.modelData.width;
        }
        readonly property var             monitorWorkspaces: OverviewService.monitorWorkspaces(panelWindow.modelData.name, panelWindow.monitorActiveWorkspaceAddress)
        readonly property real            monitorX: panelWindow.currentHyprMonitor?.x ?? panelWindow.modelData.x
        readonly property real            monitorY: panelWindow.currentHyprMonitor?.y ?? panelWindow.modelData.y
        readonly property string          nextWorkspaceAddress: OverviewService.nextWorkspaceAddress(panelWindow.monitorActiveWorkspaceAddress)
        readonly property string          staticWallpaperSource: {
            if (Paths.currentWallpaper === "")
                return "";
            if (MediaKindUtils.isVideo(Paths.currentWallpaper))
                return "file://" + MediaKindUtils.videoThumbnailPathFor(Paths.currentWallpaper) + "?v=" + WallpaperService.thumbnailVersion;
            const resolvedPath = MediaKindUtils.staticPathFor(Paths.currentWallpaper);
            return resolvedPath.startsWith("file://") ? resolvedPath : "file://" + resolvedPath;
        }
        readonly property var             workspaceToplevels: panelWindow.monitorToplevelsByWorkspace[panelWindow.effectiveWorkspaceAddress] ?? []

        property string                   activeFocusZone: "cards"
        property size                     dragCardSize: Qt.size(220, 140)
        property var                      draggedToplevel: null
        property point                    dragScenePoint: Qt.point(0, 0)
        property string                   dragTargetWorkspaceAddress: ""
        property int                      focusedCardIndex: 0
        property int                      focusedWindowIndex: 0
        property string                   hoveredWindowAddress: ""
        property string                   hoveredWorkspaceAddress: ""
        property string                   inputMode: "mouse"
        property bool                     isGridDropTarget: false
        property point                    lastPointerPosition: Qt.point(-1, -1)
        property var                      lockedToplevel: null
        property string                   pendingFocusedWindowAddress: ""
        property string                   selectedWorkspaceAddress: "1"

        function                          beginToplevelDrag(toplevel: var, sceneX: real, sceneY: real, proxyWidth: real, proxyHeight: real): void {
            panelWindow.hoveredWorkspaceAddress     = "";
            panelWindow.hoveredWindowAddress        = "";
            panelWindow.lockedToplevel              = null;
            panelWindow.pendingFocusedWindowAddress = "";
            panelWindow.draggedToplevel             = toplevel;
            panelWindow.dragScenePoint              = Qt.point(sceneX, sceneY);
            panelWindow.dragCardSize                = Qt.size(proxyWidth, proxyHeight);
            panelWindow.updateToplevelDragTarget(sceneX, sceneY);
        }

        function                          finishToplevelDrag(sceneX: real, sceneY: real): void {
            const dragged              = panelWindow.draggedToplevel;
            let targetWorkspaceAddress = "";
            if (dragged && sceneX >= 0 && sceneY >= 0) {
                const stripTarget = workspaceStrip.workspaceAddressAtScenePoint(sceneX, sceneY);
                if (stripTarget !== "")
                    targetWorkspaceAddress = stripTarget;
                else if (previewGrid.containsScenePoint(sceneX, sceneY))
                    targetWorkspaceAddress = panelWindow.selectedWorkspaceAddress;
            }
            panelWindow.draggedToplevel            = null;
            panelWindow.dragTargetWorkspaceAddress = "";
            panelWindow.isGridDropTarget           = false;
            OverviewService.moveToplevelToWorkspace(dragged, targetWorkspaceAddress);
        }

        function                          updateToplevelDragTarget(sceneX: real, sceneY: real): void {
            panelWindow.dragScenePoint = Qt.point(sceneX, sceneY);
            if (!panelWindow.draggedToplevel) {
                panelWindow.dragTargetWorkspaceAddress = "";
                panelWindow.isGridDropTarget           = false;
                return;
            }
            const sourceWorkspaceAddress = HyprlandService.toplevelWorkspaceAddress(panelWindow.draggedToplevel);
            const stripTarget            = workspaceStrip.workspaceAddressAtScenePoint(sceneX, sceneY);
            if (stripTarget !== "") {
                panelWindow.dragTargetWorkspaceAddress = stripTarget !== sourceWorkspaceAddress ? stripTarget : "";
                panelWindow.isGridDropTarget           = false;
                return;
            }
            if (previewGrid.containsScenePoint(sceneX, sceneY) && panelWindow.selectedWorkspaceAddress !== "" && panelWindow.selectedWorkspaceAddress !== sourceWorkspaceAddress) {
                panelWindow.dragTargetWorkspaceAddress = panelWindow.selectedWorkspaceAddress;
                panelWindow.isGridDropTarget           = true;
                return;
            }
            panelWindow.dragTargetWorkspaceAddress = "";
            panelWindow.isGridDropTarget           = false;
        }

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        WlrLayershell.keyboardFocus: (panelWindow.isTargetMonitor && OverviewService.isOpen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: LayerNamespaces.overview
        BackgroundEffect.blurRegion: backgroundRegion
        HyprlandWindow.visibleMask: backgroundRegion
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        screen: panelWindow.modelData

        Region {
            id: backgroundRegion

            item: panelWindow.contentItem

            Region {
                item: workspaceStrip
                radius: Appearance.rounding.large
            }
        }

        Component.onCompleted: {
            if (panelWindow.isTargetMonitor) {
                OverviewService.resetPanelToActiveWorkspace(panelWindow);
                // Wait for layer surface exclusive keyboard focus before grabbing Qt active focus.
                Qt.callLater(() => keyboardFocusScope.forceActiveFocus());
            }
        }
        onIsTargetMonitorChanged: {
            if (panelWindow.isTargetMonitor) {
                OverviewService.resetPanelToActiveWorkspace(panelWindow);
                Qt.callLater(() => keyboardFocusScope.forceActiveFocus());
            } else {
                panelWindow.hoveredWorkspaceAddress     = "";
                panelWindow.hoveredWindowAddress        = "";
                panelWindow.draggedToplevel             = null;
                panelWindow.dragTargetWorkspaceAddress  = "";
                panelWindow.isGridDropTarget            = false;
                panelWindow.lockedToplevel              = null;
                panelWindow.pendingFocusedWindowAddress = "";
            }
        }
        onMonitorActiveWorkspaceAddressChanged: OverviewService.syncPanelToActiveWorkspace(panelWindow)
        onMonitorWorkspacesChanged: OverviewService.syncWorkspacesBounds(panelWindow)
        onWorkspaceToplevelsChanged: OverviewService.syncToplevelsBounds(panelWindow)

        Connections {

            function onFollowActiveWorkspaceChanged(): void {
                if (Configs.overview.followActiveWorkspace)
                    OverviewService.syncPanelToActiveWorkspace(panelWindow);
            }

            target: Configs.overview
        }

        Connections {

            function onFocusedMonitorChanged(): void {
                if (panelWindow.isTargetMonitor && Configs.generals.followFocusMonitor)
                    OverviewService.resetPanelToActiveWorkspace(panelWindow);
            }

            target: HyprlandService
        }

        Connections {

            function onIsOpenChanged(): void {
                if (OverviewService.isOpen && panelWindow.isTargetMonitor) {
                    OverviewService.resetPanelToActiveWorkspace(panelWindow);
                    // Wait for layer surface exclusive keyboard focus before grabbing Qt active focus.
                    Qt.callLater(() => keyboardFocusScope.forceActiveFocus());
                }
            }

            target: OverviewService
        }

        HoverHandler {
            enabled: !panelWindow.isTargetMonitor && OverviewService.isOpen && Configs.generals.followFocusMonitor
            onHoveredChanged: {
                if (hovered)
                    OverviewService.requestMonitorFocus(panelWindow.modelData.name);
            }
        }

        UrgentColorPulse {
            id: urgentPulse

            running: panelWindow.isTargetMonitor && OverviewService.isOpen && panelWindow.hasUrgentWorkspace
        }

        FocusScope {
            id: keyboardFocusScope

            anchors.fill: parent
            focus: panelWindow.isTargetMonitor && OverviewService.isOpen
            Keys.onPressed: event => {
                if (OverviewService.handleKeyPress(panelWindow, event.key, event.modifiers, previewGrid.gridColumns, previewGrid.gridRows))
                    event.accepted = true;
            }

            Item {
                id: contentLayer

                property real openProgress: (panelWindow.isTargetMonitor && OverviewService.isOpen) ? 1.0 : 0.0

                anchors.fill: parent
                visible: contentLayer.openProgress > 0.001
                Behavior on openProgress {
                    NAnim {
                        duration: Appearance.animations.durations.expressiveDefaultSpatial
                        easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    }
                }

                HoverHandler {
                    blocking: false
                    enabled: panelWindow.isTargetMonitor && OverviewService.isOpen
                    onPointChanged: OverviewService.updatePointerInputMode(panelWindow, point.position)
                }

                Item {
                    id: wallpaperSource

                    anchors.fill: parent
                    visible: false

                    Image {
                        anchors.fill: parent
                        asynchronous: true
                        cache: false
                        fillMode: Image.PreserveAspectCrop
                        source: panelWindow.staticWallpaperSource
                        visible: source !== ""
                    }
                }

                KawaseBlur {
                    anchors.fill: parent
                    downsampleScale: Configs.overview.blurDownsampleScale
                    opacity: contentLayer.openProgress
                    passes: Configs.overview.blurPasses
                    radius: Configs.overview.blurRadius
                    source: wallpaperSource
                }

                StyledRect {
                    anchors.fill: parent
                    color: OverviewService.color
                    radius: 0

                    MouseArea {
                        acceptedButtons: Qt.LeftButton
                        anchors.fill: parent
                        onClicked: GlobalStates.closePanel("overview")
                    }
                }

                WindowPreviewGrid {
                    id: previewGrid

                    anchors {
                        bottom: workspaceStrip.top
                        bottomMargin: Appearance.margin.large * 2 + 24
                        left: parent.left
                        leftMargin: Appearance.margin.large * 2
                        right: parent.right
                        rightMargin: Appearance.margin.large * 2
                        top: parent.top
                        topMargin: Appearance.margin.large * 2
                    }

                    activeFocusZone: panelWindow.activeFocusZone
                    allowHover: panelWindow.isTargetMonitor && panelWindow.inputMode === "mouse" && panelWindow.draggedToplevel === null && panelWindow.lockedToplevel === null
                    captureEnabled: panelWindow.isTargetMonitor && OverviewService.isOpen
                    draggedWindowAddress: panelWindow.draggedToplevel?.address ?? ""
                    focusedWindowIndex: panelWindow.focusedWindowIndex
                    hoveredWindowAddress: panelWindow.hoveredWindowAddress
                    isDropTarget: panelWindow.draggedToplevel !== null && panelWindow.isGridDropTarget
                    lockedWindowAddress: panelWindow.lockedWindowAddress
                    monitorAspectRatio: panelWindow.monitorAspectRatio
                    opacity: contentLayer.openProgress
                    scale: 0.94 + 0.06 * contentLayer.openProgress
                    toplevels: panelWindow.workspaceToplevels
                    urgentColor: urgentPulse.color
                    workspaceAddress: panelWindow.effectiveWorkspaceAddress
                    onWindowActivated: toplevel => OverviewService.activateToplevel(toplevel, panelWindow.effectiveWorkspaceAddress)
                    onWindowCloseRequested: toplevel => toplevel?.wayland?.close()
                    onWindowDragEnded: (sceneX, sceneY) => panelWindow.finishToplevelDrag(sceneX, sceneY)
                    onWindowDragMoved: (sceneX, sceneY) => panelWindow.updateToplevelDragTarget(sceneX, sceneY)
                    onWindowDragStarted: (toplevel, sceneX, sceneY, cardWidth, cardHeight) => panelWindow.beginToplevelDrag(toplevel, sceneX, sceneY, Math.round(Math.min(260, cardWidth * 0.65)), Math.round(Math.min(165, cardHeight * 0.65)))
                    onWindowHoverEntered: (windowAddress, cardIndex) => {
                        panelWindow.hoveredWindowAddress = windowAddress;
                        panelWindow.focusedWindowIndex   = cardIndex;
                    }
                    onWindowHoverExited: windowAddress => {
                        if (panelWindow.hoveredWindowAddress === windowAddress)
                            panelWindow.hoveredWindowAddress = "";
                    }
                    onWindowLockToggled: (toplevel, cardIndex) => OverviewService.toggleLockedToplevel(panelWindow, toplevel, cardIndex)
                }

                LockedWindowIndicator {
                    id: lockedWindowIndicator

                    anchors {
                        bottom: workspaceStrip.top
                        bottomMargin: Appearance.margin.normal
                        horizontalCenter: parent.horizontalCenter
                    }

                    activeFocusZone: panelWindow.activeFocusZone
                    inputMode: panelWindow.inputMode
                    isTargetSameWorkspace: panelWindow.focusedCardWorkspaceAddress === "" || panelWindow.focusedCardWorkspaceAddress === panelWindow.lockedSourceWorkspaceAddress
                    lockedToplevel: panelWindow.lockedToplevel
                    openProgress: contentLayer.openProgress
                    targetWorkspaceLabel: panelWindow.focusedCardWorkspaceLabel
                    z: 5
                    onUnlockRequested: OverviewService.unlockToplevel(panelWindow, panelWindow.inputMode === "keyboard")
                }

                WorkspaceStrip {
                    id: workspaceStrip

                    anchors {
                        bottom: parent.bottom
                        bottomMargin: Appearance.margin.large * 2
                    }

                    x: Math.round((parent.width - width) / 2)
                    activeFocusZone: panelWindow.activeFocusZone
                    allowHover: panelWindow.isTargetMonitor && panelWindow.inputMode === "mouse" && panelWindow.draggedToplevel === null
                    allowTileDrag: panelWindow.isTargetMonitor && panelWindow.lockedToplevel === null
                    captureEnabled: panelWindow.isTargetMonitor && OverviewService.isOpen
                    dragScenePoint: panelWindow.dragScenePoint
                    dragTargetWorkspaceAddress: panelWindow.isGridDropTarget ? "" : panelWindow.activeMoveTargetWorkspaceAddress
                    draggedWindowAddress: panelWindow.draggedToplevel?.address ?? ""
                    focusedCardIndex: panelWindow.focusedCardIndex
                    hoveredWorkspaceAddress: panelWindow.hoveredWorkspaceAddress
                    isDragging: panelWindow.draggedToplevel !== null
                    lockedSourceWorkspaceAddress: panelWindow.lockedSourceWorkspaceAddress
                    monitorActiveWorkspaceAddress: panelWindow.monitorActiveWorkspaceAddress
                    monitorHeight: panelWindow.monitorHeight
                    monitorWidth: panelWindow.monitorWidth
                    monitorWorkspaces: panelWindow.monitorWorkspaces
                    monitorX: panelWindow.monitorX
                    monitorY: panelWindow.monitorY
                    nextWorkspaceAddress: panelWindow.nextWorkspaceAddress
                    opacity: contentLayer.openProgress
                    selectedWorkspaceAddress: panelWindow.selectedWorkspaceAddress
                    toplevelsByWorkspace: panelWindow.monitorToplevelsByWorkspace
                    urgentColor: urgentPulse.color
                    transform: Translate {
                        y: (1.0 - contentLayer.openProgress) * 48
                    }
                    onNewWorkspaceClicked: {
                        if (panelWindow.lockedToplevel !== null)
                            OverviewService.commitLockedWindowMove(panelWindow, panelWindow.nextWorkspaceAddress);
                        else
                            OverviewService.createNewWorkspace(panelWindow);
                    }
                    onToplevelDragEnded: (sceneX, sceneY) => panelWindow.finishToplevelDrag(sceneX, sceneY)
                    onToplevelDragMoved: (sceneX, sceneY) => panelWindow.updateToplevelDragTarget(sceneX, sceneY)
                    onToplevelDragStarted: (toplevel, sceneX, sceneY) => panelWindow.beginToplevelDrag(toplevel, sceneX, sceneY, 220, 140)
                    onWorkspaceClicked: (workspaceAddress, cardIndex) => {
                        panelWindow.inputMode                   = "mouse";
                        panelWindow.pendingFocusedWindowAddress = "";
                        if (panelWindow.lockedToplevel !== null) {
                            OverviewService.commitLockedWindowMove(panelWindow, workspaceAddress);
                            return;
                        }
                        panelWindow.activeFocusZone          = "cards";
                        panelWindow.focusedCardIndex         = cardIndex;
                        panelWindow.selectedWorkspaceAddress = workspaceAddress;
                    }
                    onWorkspaceDoubleClicked: workspaceAddress => {
                        if (panelWindow.lockedToplevel === null)
                            OverviewService.activateWorkspaceAndClose(workspaceAddress, panelWindow.modelData.name);
                    }
                    onWorkspaceHoverEntered: workspaceAddress => panelWindow.hoveredWorkspaceAddress = workspaceAddress
                    onWorkspaceHoverExited: workspaceAddress => {
                        if (panelWindow.hoveredWorkspaceAddress === workspaceAddress)
                            panelWindow.hoveredWorkspaceAddress = "";
                    }
                }

                StyledRect {
                    id: dragProxy

                    readonly property var    draggedEntry: DockService.entryForToplevel(panelWindow.draggedToplevel)
                    readonly property string draggedTitle: panelWindow.draggedToplevel?.title ?? panelWindow.draggedToplevel?.lastIpcObject?.title ?? ""

                    border.color: ColorsService.m3Colors.m3Primary
                    border.width: 2
                    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.92)
                    height: panelWindow.dragCardSize.height
                    radius: Appearance.rounding.normal
                    visible: panelWindow.draggedToplevel !== null
                    width: panelWindow.dragCardSize.width
                    x: Math.round(panelWindow.dragScenePoint.x - width / 2)
                    y: Math.round(panelWindow.dragScenePoint.y - height / 2)
                    z: 10

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: Appearance.spacing.small
                        width: Math.max(0, dragProxy.width - Appearance.padding.normal * 2)

                        IconImage {
                            Layout.alignment: Qt.AlignHCenter
                            backer.cache: true
                            implicitSize: 36
                            source: Quickshell.iconPath(dragProxy.draggedEntry?.icon ?? "", "application-x-executable")
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.Medium
                            horizontalAlignment: Text.AlignHCenter
                            text: dragProxy.draggedTitle
                        }
                    }
                }
            }
        }
    }
}
