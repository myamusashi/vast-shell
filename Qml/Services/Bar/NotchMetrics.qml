pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Services.Bar

Scope {
    id: root

    required property string activePanel
    required property real   activePanelAnchorX
    required property bool   barActive
    required property real   barHeight
    required property real   barRowWidth
    required property bool   barVisible
    required property string displayedPanel
    required property real   displayedPanelAnchorX
    required property real   filletRadius
    required property real   notifContentHeight
    required property real   parentHoleHeight
    required property real   parentHoleWidth
    required property real   parentLeftInset
    required property real   privacyContentHeight
    required property real   trayContentHeight
    required property real   workspaceBoardHeight
    required property real   workspaceBoardWidth

    readonly property real   activePanelHeight: root.panelHeightFor(root.activePanel)
    readonly property real   activePanelWidth: root.panelWidthFor(root.activePanel)
    readonly property real   barHorizontalPadding: Math.max(Appearance.padding.normal, Math.round(root.barHeight * 0.45))
    readonly property real   barLeft: Math.round(root.parentLeftInset + (root.parentHoleWidth - root.barWidth) / 2)
    readonly property real   barRight: root.barLeft + root.barWidth
    readonly property real   barWidth: root.barActive ? Math.min(root.maxNotchWidth, Math.ceil(root.barRowWidth + root.barHorizontalPadding * 2)) : 0
    readonly property real   cornerRadius: Math.max(Appearance.rounding.normal, Math.min(Appearance.rounding.large, Math.round(root.barHeight * 0.55)))
    readonly property real   displayedPanelHeight: root.panelHeightFor(root.displayedPanel)
    readonly property real   displayedPanelLeft: root.panelLeftFor(root.displayedPanel, root.displayedPanelWidth, root.displayedPanelAnchorX)
    readonly property real   displayedPanelWidth: root.panelWidthFor(root.displayedPanel)
    readonly property real   headerHeight: root.barVisible ? root.barHeight : 0
    readonly property real   maxNotchDepth: Math.max(0, Math.floor(root.parentHoleHeight - 12))
    readonly property real   maxNotchWidth: Math.max(0, Math.floor(root.parentHoleWidth - root.filletRadius * 2))
    readonly property real   maxPanelHeight: Math.max(0, root.maxNotchDepth - root.headerHeight)
    readonly property real   targetBarDepth: root.barVisible ? Math.min(root.maxNotchDepth, root.barHeight) : 0
    readonly property real   targetPanelDepth: root.activePanel !== "" ? Math.min(root.maxPanelHeight, root.activePanelHeight) : 0
    readonly property real   targetPanelLeft: root.activePanel !== "" ? root.panelLeftFor(root.activePanel, root.activePanelWidth, root.activePanelAnchorX) : root.displayedPanelLeft
    readonly property real   targetPanelWidth: root.activePanel !== "" ? root.activePanelWidth : root.displayedPanelWidth

    function                 panelHeightFor(panelName: string): real {
        if (panelName === "audio")
            return BarPanelSizing.audioPreviewHeight(root.maxPanelHeight);
        if (panelName === "dashboard")
            return BarPanelSizing.dashboardHeight(root.maxPanelHeight);
        if (panelName === "notificationCenter")
            return Math.min(520, BarPanelSizing.notificationCenterHeight(root.maxPanelHeight, 0.72));
        if (panelName === "tray")
            return BarPanelSizing.trayMenuHeight(root.trayContentHeight, root.maxPanelHeight, 48);
        if (panelName === "notifications")
            return BarPanelSizing.notificationPopupHeight(root.notifContentHeight, root.maxPanelHeight, Appearance.margin.normal * 2, 80);
        if (panelName === "mpris")
            return BarPanelSizing.mprisPreviewHeight(root.maxPanelHeight);
        if (panelName === "privacy")
            return BarPanelSizing.privacyPreviewHeight(root.privacyContentHeight, root.maxPanelHeight);
        if (panelName === "record")
            return BarPanelSizing.recordPreviewHeight(root.maxPanelHeight);
        if (panelName === "systemUsage")
            return BarPanelSizing.systemUsagePreviewHeight(root.maxPanelHeight);
        if (panelName === "workspace")
            return Math.round(Math.min(root.maxPanelHeight, root.workspaceBoardHeight));
        return 0;
    }

    function                 panelLeftFor(panelName: string, panelW: real, anchorX: real): real {
        if (panelName === "" || panelW <= 0)
            return root.barLeft;

        const screenMin = root.parentLeftInset + root.filletRadius;
        const screenMax = root.parentLeftInset + root.parentHoleWidth - root.filletRadius;
        const centerX   = anchorX >= 0 ? anchorX : (root.parentLeftInset + root.parentHoleWidth * 0.5);
        const rawLeft   = centerX - panelW * 0.5;

        if (!root.barVisible || root.barWidth <= 0)
            return Math.round(Math.max(screenMin, Math.min(rawLeft, Math.max(screenMin, screenMax - panelW))));

        if (panelW <= root.barWidth) {
            const minL = Math.max(screenMin, root.barLeft);
            const maxL = Math.min(screenMax - panelW, root.barRight - panelW);
            return Math.round(Math.max(minL, Math.min(rawLeft, Math.max(minL, maxL))));
        }

        const minL = Math.max(screenMin, root.barRight - panelW);
        const maxL = Math.min(screenMax - panelW, root.barLeft);
        return Math.round(Math.max(minL, Math.min(rawLeft, Math.max(minL, maxL))));
    }

    function                 panelWidthFor(panelName: string): real {
        if (panelName === "audio")
            return BarPanelSizing.audioPreviewWidth(root.maxNotchWidth);
        if (panelName === "dashboard")
            return BarPanelSizing.dashboardWidth(root.parentHoleWidth, root.maxNotchWidth);
        if (panelName === "notificationCenter")
            return BarPanelSizing.notificationCenterWidth(root.parentHoleWidth, root.maxNotchWidth);
        if (panelName === "tray")
            return Math.min(root.maxNotchWidth, BarPanelSizing.trayMenuWidth);
        if (panelName === "notifications")
            return BarPanelSizing.notificationPopupWidth(root.parentHoleWidth, root.maxNotchWidth);
        if (panelName === "mpris")
            return BarPanelSizing.mprisPreviewWidth(root.maxNotchWidth);
        if (panelName === "privacy")
            return BarPanelSizing.privacyPreviewWidth(root.maxNotchWidth);
        if (panelName === "record")
            return BarPanelSizing.recordPreviewWidth(root.maxNotchWidth);
        if (panelName === "systemUsage")
            return BarPanelSizing.systemUsagePreviewWidth(root.maxNotchWidth);
        if (panelName === "workspace")
            return Math.min(root.maxNotchWidth, root.workspaceBoardWidth);
        return 0;
    }
}
