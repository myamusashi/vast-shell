pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Base
import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.States
import qs.Modules.Drawers.Bar.Notch
import qs.Services.Bar
import qs.Services.Theme

Item {
    id: root

    required property real         barHeight
    required property bool         barOpen
    required property ScreenBorder border
    required property ShellScreen  monitor

    readonly property bool         barVisible: Configs.bar.compactNotch && root.onFocusedMonitor && root.barOpen
    readonly property list<Item>   blurMaskItems: [barBlurMask, panelBlurMask]
    readonly property var          borderShadowCutouts: {
        if (root.snappedTotalDepth <= 0)
            return [];

        const hasBar    = root.snappedBarDepth > 0 && notchMetrics.barWidth > 0;
        const baseLeft  = hasBar ? notchMetrics.barLeft : root.snappedPanelLeft;
        const baseRight = hasBar ? notchMetrics.barRight : (root.snappedPanelLeft + root.snappedPanelWidth);
        const baseDepth = hasBar ? root.snappedBarDepth : root.snappedPanelDepth;
        if (baseRight <= baseLeft || baseDepth <= 0)
            return [];

        const baseFillet = Math.min(root.filletRadius, baseDepth * 0.5);
        return [
            {
                edge: Qt.TopEdge,
                start: Math.floor(baseLeft - baseFillet),
                end: Math.ceil(baseRight + baseFillet)
            }
        ];
    }
    readonly property real         boundsLeft: Math.floor(root.unionLeft - root.filletRadius)
    readonly property real         boundsRight: Math.ceil(root.unionRight + root.filletRadius)
    readonly property real         filletRadius: 24
    readonly property bool         hasBarShape: root.snappedBarDepth > 0 && notchMetrics.barWidth > 0
    readonly property bool         hasPanelShape: root.snappedPanelDepth > 0 && root.snappedPanelWidth > 0
    readonly property list<Item>   maskItems: [barMask, panelMask]
    readonly property bool         onFocusedMonitor: FocusedMonitorState.isOnFocusedMonitor(root.monitor.name)
    readonly property real         panelCornerRadius: Math.min(notchMetrics.cornerRadius, root.snappedPanelWidth * 0.5, root.snappedPanelDepth * 0.5)
    readonly property bool         panelExpanded: stateController.isExpanded || root.resizingToButton || root.openingFromButton || root.snappedPanelDepth > 0
    readonly property bool         panelOverhangsBar: root.hasBarShape && root.hasPanelShape && (root.snappedPanelLeft < notchMetrics.barLeft || (root.snappedPanelLeft + root.snappedPanelWidth) > notchMetrics.barRight)
    readonly property real         parentHoleHeight: parent?.holeHeight ?? (parent ? parent.height : 0) // qmllint disable missing-property
    readonly property real         parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real         parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real         parentTopInset: parent?.topInset ?? 0 // qmllint disable missing-property
    readonly property bool         pointerHovered: barHoverHandler.hovered || barDropArea.containsDrag || stateController.bodyHovered || stateController.triggerHovered
    readonly property real         shadowExtent: (root.shadowBlur > 0 && root.shadowColor.a > 0) ? root.shadowBlur : 0
    readonly property real         shadowGuardPadding: 2
    readonly property real         shadowQuadExtent: root.shadowExtent > 0 ? Math.ceil(root.shadowExtent) + root.shadowGuardPadding : 0
    readonly property real         snappedBarDepth: Math.max(0, Math.round(root.animatedBarDepth))
    readonly property real         snappedPanelDepth: Math.max(0, Math.round(root.animatedPanelDepth))
    readonly property real         snappedPanelLeft: Math.round(root.animatedPanelLeft)
    readonly property real         snappedPanelWidth: Math.max(0, Math.round(root.animatedPanelWidth))
    readonly property real         snappedTotalDepth: root.snappedBarDepth + root.snappedPanelDepth
    readonly property real         stepFilletRadius: Appearance.rounding.normal
    readonly property real         unionLeft: {
        if (root.hasBarShape && root.hasPanelShape)
            return Math.min(notchMetrics.barLeft, root.snappedPanelLeft);
        return root.hasBarShape ? notchMetrics.barLeft : root.snappedPanelLeft;
    }
    readonly property real         unionRight: {
        if (root.hasBarShape && root.hasPanelShape)
            return Math.max(notchMetrics.barRight, root.snappedPanelLeft + root.snappedPanelWidth);
        return root.hasBarShape ? notchMetrics.barRight : (root.snappedPanelLeft + root.snappedPanelWidth);
    }
    readonly property list<Item>   visibleMaskItems: [barVisibleMask, panelVisibleMask]

    property bool                  alignedToButton: false
    property real                  animatedBarDepth: notchMetrics.targetBarDepth
    property real                  animatedPanelDepth: root.panelOpenTarget ? notchMetrics.targetPanelDepth : (root.resizingToButton ? root.closingHoldDepth : 0)
    property real                  animatedPanelLeft: root.alignedToButton ? root.buttonTargetLeft : notchMetrics.targetPanelLeft
    property real                  animatedPanelWidth: root.alignedToButton ? root.buttonTargetWidth : notchMetrics.targetPanelWidth
    property real                  buttonTargetLeft: 0
    property real                  buttonTargetWidth: 0
    property real                  closingHoldDepth: 0
    property real                  lastBarWidth: 360
    property bool                  openingFromButton: false
    property bool                  panelOpenTarget: false
    property bool                  resizingToButton: false
    property real                  shadowBlur: root.border.shadowBlur
    property color                 shadowColor: root.border.shadowColor
    property real                  shadowSolidity: root.border.shadowSolidity

    function                       computeButtonTarget(panelName: string, allowBarFallback: bool): bool {
        if (!root.hasBarShape || notchMetrics.barWidth <= 0)
            return false;
        const buttonBounds = stateController.resolveCloseBounds(panelName);
        if (buttonBounds && buttonBounds.width > 0) {
            const targetWidth      = Math.max(0, Math.min(notchMetrics.barWidth, Math.round(buttonBounds.width)));
            const targetLeft       = Math.max(notchMetrics.barLeft, Math.min(Math.round(buttonBounds.left), notchMetrics.barRight - targetWidth));
            root.buttonTargetLeft  = targetLeft;
            root.buttonTargetWidth = targetWidth;
            return true;
        }
        if (allowBarFallback) {
            root.buttonTargetLeft  = notchMetrics.barLeft;
            root.buttonTargetWidth = notchMetrics.barWidth;
            return true;
        }
        return false;
    }

    function                       finishBarOpenIfIdle(): void {
        if (root.openingFromButton && !panelDepthAnimation.running) {
            root.openingFromButton = false;
            root.alignedToButton   = false;
        }
    }

    function                       finishBarResizeIfIdle(): void {
        if (root.resizingToButton && !panelLeftAnimation.running && !panelWidthAnimation.running)
            root.resizingToButton = false;
    }

    function                       syncButtonTarget(): void {
        if (!root.alignedToButton)
            return;
        const panelName = stateController.activePanel !== "" ? stateController.activePanel : stateController.displayedPanel;
        root.computeButtonTarget(panelName, root.panelOverhangsBar);
    }

    height: root.snappedTotalDepth
    visible: root.snappedTotalDepth > 0 && width > 0
    width: Math.max(0, root.boundsRight - root.boundsLeft)
    x: root.boundsLeft
    y: Math.round(root.parentTopInset)
    Component.onCompleted: {
        if (stateController.isExpanded)
            root.panelOpenTarget = true;
    }
    onHasBarShapeChanged: {
        if (!root.hasBarShape) {
            if (root.openingFromButton) {
                root.openingFromButton = false;
                root.alignedToButton   = false;
            }
            if (root.resizingToButton) {
                root.resizingToButton = false;
                root.alignedToButton  = false;
                root.panelOpenTarget  = false;
            }
        }
    }
    onSnappedPanelDepthChanged: {
        if (!stateController.isExpanded && root.snappedPanelDepth === 0) {
            root.openingFromButton = false;
            root.resizingToButton  = false;
            root.alignedToButton   = false;
        }
    }
    Behavior on animatedBarDepth {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on animatedPanelDepth {
        NAnim {
            id: panelDepthAnimation

            duration: root.openingFromButton ? Appearance.animations.durations.small : Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: root.openingFromButton ? Appearance.animations.curves.standard : Appearance.animations.curves.expressiveDefaultSpatial
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishBarOpenIfIdle)
        }
    }
    Behavior on animatedPanelLeft {
        enabled: root.snappedPanelDepth > 0

        NAnim {
            id: panelLeftAnimation

            duration: root.resizingToButton ? Appearance.animations.durations.small : Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: root.resizingToButton ? Appearance.animations.curves.standard : Appearance.animations.curves.expressiveDefaultSpatial
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishBarResizeIfIdle)
        }
    }
    Behavior on animatedPanelWidth {
        enabled: root.snappedPanelDepth > 0

        NAnim {
            id: panelWidthAnimation

            duration: root.resizingToButton ? Appearance.animations.durations.small : Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: root.resizingToButton ? Appearance.animations.curves.standard : Appearance.animations.curves.expressiveDefaultSpatial
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishBarResizeIfIdle)
        }
    }

    NotchController {
        id: stateController

        onFocusedMonitor: root.onFocusedMonitor
        panelHasDepth: root.snappedPanelDepth > 0
        onIsExpandedChanged: {
            if (stateController.isExpanded) {
                const panelName       = stateController.activePanel;
                const targetWidth     = notchMetrics.panelWidthFor(panelName);
                const targetLeft      = notchMetrics.panelLeftFor(panelName, targetWidth, stateController.anchorXFor(panelName));
                const targetOverhangs = targetLeft < notchMetrics.barLeft || (targetLeft + targetWidth) > notchMetrics.barRight;
                const canEmerge       = Configs.bar.compactNotch && root.onFocusedMonitor && root.barVisible && root.hasBarShape && (root.snappedPanelDepth === 0 || (!root.resizingToButton && root.alignedToButton && panelName === stateController.displayedPanel));

                root.resizingToButton = false;
                if (canEmerge && root.computeButtonTarget(panelName, targetOverhangs) && (Math.abs(targetLeft - root.buttonTargetLeft) > 1 || Math.abs(targetWidth - root.buttonTargetWidth) > 1)) {
                    root.openingFromButton = true;
                    root.alignedToButton   = true;
                    root.panelOpenTarget   = true;
                    // Defer past Behavior's synchronous stop-then-start retargeting.
                    Qt.callLater(root.finishBarOpenIfIdle);
                } else {
                    root.openingFromButton = false;
                    root.alignedToButton   = false;
                    root.panelOpenTarget   = true;
                }
                return;
            }
            if (root.openingFromButton) {
                root.openingFromButton = false;
                root.resizingToButton  = false;
                root.alignedToButton   = true;
                root.panelOpenTarget   = false;
                return;
            }
            if (Configs.bar.compactNotch && root.onFocusedMonitor && root.barVisible && root.hasBarShape && root.hasPanelShape && root.computeButtonTarget(stateController.displayedPanel, root.panelOverhangsBar) && (Math.abs(root.snappedPanelLeft - root.buttonTargetLeft) > 1 || Math.abs(root.snappedPanelWidth - root.buttonTargetWidth) > 1)) {
                root.closingHoldDepth  = root.animatedPanelDepth;
                root.openingFromButton = false;
                root.resizingToButton  = true;
                root.alignedToButton   = true;
                root.panelOpenTarget   = false;
                // Defer past Behavior's synchronous stop-then-start retargeting.
                Qt.callLater(root.finishBarResizeIfIdle);
            } else {
                root.openingFromButton = false;
                root.resizingToButton  = false;
                root.alignedToButton   = false;
                root.panelOpenTarget   = false;
            }
        }
    }

    NotchMetrics {
        id: notchMetrics

        activePanel: stateController.activePanel
        activePanelAnchorX: stateController.anchorXFor(stateController.activePanel)
        barActive: Configs.bar.compactNotch && root.onFocusedMonitor && (root.barVisible || root.snappedBarDepth > 0)
        barHeight: root.barHeight
        barRowWidth: barHeaderLoader.item ? barHeaderLoader.item.contentWidth : 0 // qmllint disable missing-property
        barVisible: root.barVisible
        displayedPanel: stateController.displayedPanel
        displayedPanelAnchorX: stateController.anchorXFor(stateController.displayedPanel)
        filletRadius: root.filletRadius
        notifContentHeight: panelHost.notifContentHeight
        parentHoleHeight: root.parentHoleHeight
        parentHoleWidth: root.parentHoleWidth
        parentLeftInset: root.parentLeftInset
        privacyContentHeight: panelHost.privacyContentHeight
        trayContentHeight: panelHost.trayContentHeight
        workspaceBoardHeight: panelHost.workspaceBoardHeight
        workspaceBoardWidth: panelHost.workspaceBoardWidth
        onBarLeftChanged: root.syncButtonTarget()
        onBarWidthChanged: {
            if (barWidth > 0)
                root.lastBarWidth = barWidth;
            root.syncButtonTarget();
        }
    }

    TopNotchShape {
        barDepth: root.snappedBarDepth
        barLeft: notchMetrics.barLeft - root.x + root.shadowQuadExtent
        barRight: notchMetrics.barRight - root.x + root.shadowQuadExtent
        borderOverlap: 1
        color: GlobalStates.drawerColors
        cornerRadius: notchMetrics.cornerRadius
        filletRadius: root.filletRadius
        hasTopBorderShadow: root.parentTopInset > 0 ? 1.0 : 0.0
        height: root.height + root.shadowQuadExtent
        panelDepth: root.snappedPanelDepth
        panelLeft: root.snappedPanelLeft - root.x + root.shadowQuadExtent
        panelRight: root.snappedPanelLeft + root.snappedPanelWidth - root.x + root.shadowQuadExtent
        shadowBlur: root.shadowExtent
        shadowColor: root.shadowColor
        shadowSolidity: root.shadowSolidity
        stepFilletRadius: root.stepFilletRadius
        width: root.width + root.shadowQuadExtent * 2
        x: -root.shadowQuadExtent
        y: 0
    }

    Item {
        id: barBlurMask

        height: root.snappedBarDepth
        visible: root.hasBarShape
        width: notchMetrics.barWidth
        x: notchMetrics.barLeft - root.x
        y: 0
    }

    Item {
        id: barMask

        height: root.snappedBarDepth
        visible: root.hasBarShape
        width: notchMetrics.barWidth + root.filletRadius * 2
        x: notchMetrics.barLeft - root.filletRadius - root.x
        y: 0
    }

    Item {
        id: barVisibleMask

        height: barMask.height + root.shadowQuadExtent
        visible: barMask.visible
        width: barMask.width + root.shadowQuadExtent * 2
        x: barMask.x - root.shadowQuadExtent
        y: 0
    }

    Item {
        id: panelBlurMask

        height: root.snappedPanelDepth
        visible: root.hasPanelShape
        width: root.snappedPanelWidth
        x: root.snappedPanelLeft - root.x
        y: root.snappedBarDepth
    }

    Item {
        id: panelMask

        readonly property real leftPad: !root.hasBarShape ? root.filletRadius : Math.max(0, Math.min(root.stepFilletRadius, root.snappedPanelLeft - notchMetrics.barLeft))
        readonly property real rightPad: !root.hasBarShape ? root.filletRadius : Math.max(0, Math.min(root.stepFilletRadius, notchMetrics.barRight - (root.snappedPanelLeft + root.snappedPanelWidth)))

        height: root.snappedPanelDepth
        visible: root.hasPanelShape
        width: root.snappedPanelWidth + leftPad + rightPad
        x: root.snappedPanelLeft - leftPad - root.x
        y: root.snappedBarDepth
    }

    Item {
        id: panelVisibleMask

        readonly property real topShadowPad: root.hasBarShape && (root.snappedPanelLeft < notchMetrics.barLeft || (root.snappedPanelLeft + root.snappedPanelWidth) > notchMetrics.barRight) ? Math.min(root.shadowQuadExtent, root.snappedBarDepth) : 0

        height: panelMask.height + root.shadowQuadExtent + topShadowPad
        visible: panelMask.visible
        width: panelMask.width + root.shadowQuadExtent * 2
        x: panelMask.x - root.shadowQuadExtent
        y: panelMask.y - topShadowPad
    }

    Item {
        id: barClip

        clip: true
        height: root.snappedBarDepth
        visible: root.hasBarShape
        width: notchMetrics.barWidth
        x: notchMetrics.barLeft - root.x
        y: 0

        Loader {
            id: barHeaderLoader

            active: Configs.bar.compactNotch && root.onFocusedMonitor && (root.barVisible || root.snappedBarDepth > 0)
            asynchronous: false
            height: root.barHeight
            width: notchMetrics.barWidth
            x: 0
            y: 0
            sourceComponent: NotchBarHeader {
                barHeight: root.barHeight
                horizontalPadding: notchMetrics.barHorizontalPadding
                leftContent: Component {

                    Left {
                        compactMode: true
                        implicitHeight: root.barHeight
                        monitor: root.monitor
                        notchController: stateController
                        screenBorder: root.border
                        spacing: Appearance.spacing.small
                    }
                }
                middleContent: Component {

                    Middle {
                        compactMode: true
                        implicitHeight: root.barHeight
                        monitor: root.monitor
                        notchController: stateController
                        screenBorder: root.border
                        spacing: Appearance.spacing.small
                    }
                }
                rightContent: Component {

                    Right {
                        compactMode: true
                        implicitHeight: root.barHeight
                        layoutDirection: Qt.RightToLeft
                        monitor: root.monitor
                        notchController: stateController
                        screenBorder: root.border
                        spacing: Appearance.spacing.small
                    }
                }
            }
        }
    }

    Rectangle {
        id: headerDivider

        readonly property real overlapLeft: Math.max(notchMetrics.barLeft, root.snappedPanelLeft)
        readonly property real overlapRight: Math.min(notchMetrics.barRight, root.snappedPanelLeft + root.snappedPanelWidth)

        color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
        height: 1
        opacity: root.barVisible && stateController.isExpanded && !root.openingFromButton && width > 0 ? 1 : 0
        visible: opacity > 0
        width: Math.max(0, overlapRight - overlapLeft - Appearance.margin.normal * 2)
        x: overlapLeft + Appearance.margin.normal - root.x
        y: root.snappedBarDepth
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }
    }

    Item {
        id: panelClip

        clip: true
        height: root.snappedPanelDepth
        visible: root.hasPanelShape
        width: root.snappedPanelWidth
        x: root.snappedPanelLeft - root.x
        y: root.snappedBarDepth

        NotchPanelHost {
            id: panelHost

            activeCornerRadius: root.panelCornerRadius
            anchors.fill: parent
            controller: stateController
            maxPanelHeight: notchMetrics.maxPanelHeight
            maxPanelWidth: notchMetrics.maxNotchWidth
            metrics: notchMetrics
            revealed: stateController.isExpanded && !root.openingFromButton
        }
    }

    DropArea {
        id: barDropArea

        anchors.fill: parent
        enabled: root.visible
        z: -1
    }

    HoverHandler {
        id: barHoverHandler

        enabled: root.visible
    }
}
