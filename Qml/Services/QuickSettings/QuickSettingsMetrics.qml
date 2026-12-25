pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Base
import qs.Core.Configs

Scope {
    id: root

    required property bool eligible
    required property rect hole
    required property real panelAnchorY
    required property real panelCloseHeight
    required property real panelCloseTop
    required property real panelContentHeight
    required property bool panelOpen
    required property real railContentHeight
    required property bool railOpen

    readonly property real closePanelHeight: hasCloseTarget ? Math.min(maximumPanelHeight, Math.round(panelCloseHeight)) : Math.min(maximumPanelHeight, railHeight)
    readonly property real closePanelTop: {
        const targetTop  = hasCloseTarget ? Math.round(panelCloseTop) : railTop;
        const minimumTop = hole.top + panelMargin;
        const maximumTop = minimumTop + Math.max(0, maximumPanelHeight - closePanelHeight);
        return Math.max(minimumTop, Math.min(targetTop, maximumTop));
    }
    readonly property real edgeSensorWidth: railLeft + Math.min(6, hole.width)
    readonly property bool hasCloseTarget: panelCloseHeight > 0
    readonly property real maximumPanelHeight: Math.max(0, hole.height - panelMargin * 2)
    readonly property rect panelBounds: Qt.rect(panelLeft, panelTop, panelWidth, panelHeight)
    readonly property bool panelFits: preferredPanelWidth > panelMargin * 2 && maximumPanelHeight > panelMargin * 2
    readonly property real panelHeight: Math.max(0, Math.min(Math.floor(maximumPanelHeight), Math.round(animatedPanelHeight)))
    readonly property real panelLeft: railLeft + railWidth
    readonly property real panelMargin: Appearance.margin.normal
    readonly property bool panelNeedsCloseResize: closePanelHeight > 0 && (Math.abs(panelTop - closePanelTop) > 1 || Math.abs(panelHeight - closePanelHeight) > 1)
    readonly property bool panelRevealed: panelOpen && !openingFromTile && preferredPanelWidth > 0 && panelWidth >= preferredPanelWidth
    readonly property real panelTop: Math.round(Math.max(hole.top + panelMargin, Math.min(animatedPanelTop, hole.bottom - panelMargin - panelHeight)))
    readonly property real panelWidth: Math.max(0, Math.min(Math.floor(hole.right - panelMargin) - panelLeft, Math.round(animatedPanelWidth)))
    readonly property real preferredPanelWidth: Math.max(0, Math.min(380, Math.floor(hole.right - panelMargin) - railLeft - preferredRailWidth))
    readonly property real preferredRailWidth: Math.min(Math.floor(hole.width), Math.max(52, Math.ceil(Appearance.fonts.size.small * 4.3)))
    readonly property rect railBounds: Qt.rect(railLeft, railTop, railWidth, railHeight)
    readonly property real railFillet: Math.min(24, Math.floor(hole.height / 8))
    readonly property real railHeight: Math.max(0, Math.min(Math.ceil(railContentHeight + railPadding * 2), Math.floor(hole.height) - railFillet * 2))
    readonly property real railLeft: Math.round(hole.left)
    readonly property real railPadding: Appearance.margin.small
    readonly property real railTop: Math.round(hole.top + (hole.height - railHeight) / 2)
    readonly property real railWidth: Math.max(0, Math.min(preferredRailWidth, Math.round(animatedRailWidth)))
    readonly property real targetPanelTop: {
        const top = root.hole.top + root.panelMargin;
        return Math.max(top, Math.min(root.panelAnchorY - root.panelContentHeight / 2, top + root.maximumPanelHeight - root.panelContentHeight));
    }

    property bool          alignedToTile: false
    property real          animatedPanelHeight: alignedToTile ? closePanelHeight : panelContentHeight
    property real          animatedPanelTop: alignedToTile ? closePanelTop : targetPanelTop
    property real          animatedPanelWidth: panelExpanded ? preferredPanelWidth : (resizingToTile ? closingHoldWidth : 0)
    property real          animatedRailWidth: railOpen ? preferredRailWidth : 0
    property real          closingHoldWidth: 0
    property bool          openingFromTile: false
    property bool          panelExpanded: false
    property bool          resizingToTile: false

    function               finishTileOpenIfIdle(): void {
        if (root.openingFromTile && !panelWidthAnimation.running) {
            root.openingFromTile = false;
            root.alignedToTile   = false;
        }
    }

    function               finishTileResizeIfIdle(): void {
        if (root.resizingToTile && !panelHeightAnimation.running && !panelTopAnimation.running)
            root.resizingToTile = false;
    }

    Component.onCompleted: {
        if (root.panelOpen)
            root.panelExpanded = true;
    }
    onEligibleChanged: {
        if (!root.eligible) {
            root.openingFromTile = false;
            root.resizingToTile  = false;
            root.alignedToTile   = false;
            root.panelExpanded   = false;
        }
    }
    onPanelFitsChanged: {
        if (!root.panelFits) {
            root.openingFromTile = false;
            root.resizingToTile  = false;
            root.alignedToTile   = false;
            root.panelExpanded   = false;
        }
    }
    onPanelOpenChanged: {
        if (root.panelOpen) {
            const shouldEmergeFromTile = root.eligible && root.panelFits && root.railWidth > 0 && root.railHeight > 0 && (root.panelWidth === 0 || (!root.resizingToTile && root.alignedToTile && root.panelWidth < root.preferredPanelWidth));
            root.resizingToTile        = false;
            if (shouldEmergeFromTile) {
                root.alignedToTile   = true;
                root.openingFromTile = true;
                root.panelExpanded   = true;
                // Defer past Behavior's synchronous stop-then-start retargeting.
                Qt.callLater(root.finishTileOpenIfIdle);
            } else {
                root.openingFromTile = false;
                root.alignedToTile   = false;
                root.panelExpanded   = true;
            }
            return;
        }
        if (root.openingFromTile) {
            root.openingFromTile = false;
            root.resizingToTile  = false;
            root.alignedToTile   = true;
            root.panelExpanded   = false;
            return;
        }
        if (root.eligible && root.panelFits && root.panelWidth > 0 && root.railWidth > 0 && root.railHeight > 0 && root.panelNeedsCloseResize) {
            root.closingHoldWidth = root.animatedPanelWidth;
            root.alignedToTile    = true;
            root.resizingToTile   = true;
            root.panelExpanded    = false;
            // Defer past Behavior's synchronous stop-then-start retargeting.
            Qt.callLater(root.finishTileResizeIfIdle);
        } else {
            root.openingFromTile = false;
            root.resizingToTile  = false;
            root.alignedToTile   = false;
            root.panelExpanded   = false;
        }
    }
    onPanelWidthChanged: {
        if (!root.panelOpen && root.panelWidth === 0) {
            root.openingFromTile = false;
            root.resizingToTile  = false;
            root.alignedToTile   = false;
        }
    }
    Behavior on animatedPanelHeight {
        enabled: root.panelWidth > 0 && root.eligible

        NAnim {
            id: panelHeightAnimation

            duration: Appearance.animations.durations.small
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishTileResizeIfIdle)
        }
    }
    Behavior on animatedPanelTop {
        enabled: root.panelWidth > 0 && root.eligible

        NAnim {
            id: panelTopAnimation

            duration: Appearance.animations.durations.small
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishTileResizeIfIdle)
        }
    }
    Behavior on animatedPanelWidth {
        enabled: root.eligible && root.panelFits

        NAnim {
            id: panelWidthAnimation

            duration: Appearance.animations.durations.small
            // Defer past Behavior's synchronous stop-then-start retargeting.
            onRunningChanged: Qt.callLater(root.finishTileOpenIfIdle)
        }
    }
    Behavior on animatedRailWidth {
        enabled: root.eligible

        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
}
