pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.States
import qs.Services.Capture
import qs.Services.Hyprland

Scope {
    id: root

    required property real        animatedPanelWidth
    required property bool        edgeHovered
    required property bool        holdingDetail
    required property string      hoveredWidget
    required property bool        keyboardFocusMonitor
    required property ShellScreen monitor
    required property bool        onFocusedMonitor
    required property bool        panelFits
    required property bool        panelHasWidth
    required property bool        panelHovered
    required property bool        railHovered

    readonly property bool        commandOpen: eligible && GlobalStates.isQuickSettingsOpen
    readonly property bool        eligible: onFocusedMonitor && !GlobalStates.isLockscreenOpen
    readonly property bool        hasTiledToplevel: eligible && HyprlandService.workspaceHasTiledToplevel(monitor)
    readonly property bool        keyboardActive: commandOpen && keyboardFocusMonitor && GlobalStates.keyboardFocusOwner === "quickSettings"
    readonly property string      previewCandidate: eligible && panelFits && !holdingDetail && !hoverBlocked && railHovered && hoveredWidget !== suppressedWidget ? hoveredWidget : ""
    readonly property bool        previewOpen: eligible && (hoverOpen || selectedWidget !== "")
    readonly property bool        railOpen: eligible && (!hasTiledToplevel || commandOpen || previewOpen || animatedPanelWidth > 0)
    readonly property bool        triggerHovered: railHovered || edgeHovered

    property string               displayedWidget: ""
    property bool                 hoverBlocked: false
    property bool                 hoverOpen: false
    property bool                 latched: false
    property string               selectedWidget: ""
    property string               suppressedWidget: ""

    signal                        overlaysDismissalRequested

    function                      activateWidget(widget: string): void {
        if (!root.eligible)
            return;
        if (widget === "colorPicker") {
            root.dismiss();
            ColorPickerService.openFromQuickSettings();
            return;
        }
        if (!root.panelFits || root.holdingDetail)
            return;
        if (root.latched && root.selectedWidget === widget) {
            root.suppressedWidget = widget;
            root.closeDetail();
            return;
        }
        root.latched        = true;
        root.selectedWidget = widget;
    }

    function                      closeDetail(): void {
        root.selectedWidget = "";
        root.latched        = false;
        if (!root.panelHasWidth)
            root.displayedWidget = "";
    }

    function                      dismiss(): void {
        root.hoverBlocked     = root.triggerHovered;
        root.hoverOpen        = false;
        root.suppressedWidget = "";
        root.closeDetail();
        root.overlaysDismissalRequested();
    }

    function                      dismissIfOpen(): bool {
        if (!root.commandOpen && root.selectedWidget === "")
            return false;
        GlobalStates.closePanel("quickSettings");
        return true;
    }

    function                      open(): void {
        GlobalStates.openPanel("quickSettings");
    }

    Component.onDestruction: GlobalStates.setQuickSettingsPreview(root, false)
    onEligibleChanged: {
        if (!eligible) {
            dismiss();
            displayedWidget = "";
        }
    }
    onHoveredWidgetChanged: {
        if (suppressedWidget !== hoveredWidget)
            suppressedWidget = "";
    }
    onPanelFitsChanged: {
        if (!panelFits) {
            closeDetail();
            overlaysDismissalRequested();
            displayedWidget = "";
        }
    }
    onPanelHasWidthChanged: {
        if (!panelHasWidth && selectedWidget === "")
            displayedWidget = "";
    }
    onPreviewCandidateChanged: {
        if (previewCandidate !== "")
            selectedWidget = previewCandidate;
    }
    onPreviewOpenChanged: GlobalStates.setQuickSettingsPreview(root, previewOpen)
    onSelectedWidgetChanged: {
        if (selectedWidget !== "")
            displayedWidget = selectedWidget;
    }
    onTriggerHoveredChanged: {
        if (!triggerHovered)
            hoverBlocked = false;
        else if (!hoverBlocked)
            hoverOpen = true;
    }

    Connections {

        function onQuickSettingsDismissed(): void {
            root.dismiss();
        }

        target: GlobalStates
    }

    Timer {
        interval: 200
        running: root.previewOpen && !root.latched && !root.holdingDetail && !root.triggerHovered && !root.panelHovered
        onTriggered: {
            root.hoverOpen = false;
            root.closeDetail();
        }
    }
}
