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
    required property real panelContentHeight
    required property bool panelOpen
    required property real railContentHeight
    required property bool railOpen

    readonly property real edgeSensorWidth: railLeft + Math.min(6, hole.width)
    readonly property real maximumPanelHeight: Math.max(0, hole.height - panelMargin * 2)
    readonly property rect panelBounds: Qt.rect(panelLeft, panelTop, panelWidth, panelHeight)
    readonly property bool panelFits: preferredPanelWidth > panelMargin * 2 && maximumPanelHeight > panelMargin * 2
    readonly property real panelHeight: Math.max(0, Math.min(Math.floor(maximumPanelHeight), Math.round(animatedPanelHeight)))
    readonly property real panelLeft: railLeft + railWidth
    readonly property real panelMargin: Appearance.margin.normal
    readonly property bool panelRevealed: panelWidth >= preferredPanelWidth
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

    property real          animatedPanelHeight: panelContentHeight
    property real          animatedPanelTop: targetPanelTop
    property real          animatedPanelWidth: panelOpen ? preferredPanelWidth : 0
    property real          animatedRailWidth: railOpen ? preferredRailWidth : 0

    Behavior on animatedPanelHeight {
        enabled: root.panelWidth > 0 && root.eligible

        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
    Behavior on animatedPanelTop {
        enabled: root.panelWidth > 0 && root.eligible

        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
    Behavior on animatedPanelWidth {
        enabled: root.eligible && root.panelFits

        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
    Behavior on animatedRailWidth {
        enabled: root.eligible

        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
}
