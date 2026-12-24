pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Services.Capture
import qs.Services.Notifications

Scope {
    id: root

    required property bool   onFocusedMonitor

    readonly property string activePanel: {
        if (!Configs.bar.compactNotch || !root.onFocusedMonitor)
            return "";
        const hasPopups = NotificationsService.popups.length > 0;
        if (GlobalStates.hasInlineReply && hasPopups)
            return "notifications";
        if (GlobalStates.isNotificationCenterOpen)
            return "notificationCenter";
        if (GlobalStates.isDashboardOpen)
            return "dashboard";
        if (root.hoverPanelShowing && root.canShowHoverPanel(root.activeHoverPanel))
            return root.activeHoverPanel;
        if (hasPopups)
            return "notifications";
        return "";
    }
    readonly property bool   hoverPanelShowing: root.activeHoverPanel !== "" && (root.triggerHovered || root.bodyHovered || root.grace || (root.activeHoverPanel === "dashboard" && root.isTodoEditing) || (root.activeHoverPanel === "notificationCenter" && GlobalStates.hasInlineReply))
    readonly property bool   isExpanded: root.activePanel !== ""
    readonly property bool   isTodoEditing: GlobalStates.isAddTodoListOpen || GlobalStates.isEditTodoListOpen

    property string          activeHoverPanel: ""
    property bool            bodyHovered: false
    property string          displayedPanel: ""
    property bool            grace: false
    property var             panelAnchors: ({})
    property var             trayMenu: null
    property bool            triggerHovered: false
    property int             workspaceId: 0
    property var             workspaceToplevels: []

    function                 activateHoverPanel(panelName: string, anchorX: real): void {
        closeTimer.stop();
        clearHoverTimer.stop();
        root.grace = false;
        root.setPanelAnchorX(panelName, anchorX);
        root.activeHoverPanel = panelName;
        root.triggerHovered   = true;
        if (panelName !== "dashboard" && GlobalStates.isDashboardOpen)
            GlobalStates.isDashboardOpen = false;
        if (panelName !== "notificationCenter" && GlobalStates.isNotificationCenterOpen)
            GlobalStates.isNotificationCenterOpen = false;
    }

    function                 anchorXFor(panelName: string): real {
        const value = root.panelAnchors[panelName];
        return value !== undefined ? value : -1;
    }

    function                 canShowHoverPanel(panelName: string): bool {
        if (panelName === "dashboard" || panelName === "notificationCenter" || panelName === "audio")
            return true;
        if (panelName === "tray")
            return root.trayMenu !== null;
        if (panelName === "mpris")
            return PlayersService.active !== null;
        if (panelName === "privacy")
            return PrivacyService.activeAppNames.length > 0;
        if (panelName === "record")
            return ScreenRecorderService.isRecording;
        if (panelName === "systemUsage")
            return !GlobalStates.isSystemMonitorOpen;
        if (panelName === "workspace")
            return root.workspaceToplevels !== null && root.workspaceToplevels.length > 0;
        return false;
    }

    function                 centerXOf(item: Item): real {
        return item ? Math.round(item.mapToItem(null, item.width / 2, 0).x) : -1; // qmllint disable
    }

    function                 closeHoverImmediately(): void {
        closeTimer.stop();
        clearHoverTimer.stop();
        root.triggerHovered     = false;
        root.bodyHovered        = false;
        root.grace              = false;
        root.activeHoverPanel   = "";
        root.trayMenu           = null;
        root.workspaceId        = 0;
        root.workspaceToplevels = [];
    }

    function                 enterAudio(anchorX: real): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("audio", anchorX);
    }

    function                 enterDashboard(anchorX: real): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("dashboard", anchorX);
    }

    function                 enterMpris(anchorX: real): void {
        if (!root.hoverAllowed() || PlayersService.active === null)
            return;
        root.activateHoverPanel("mpris", anchorX);
    }

    function                 enterNotificationCenter(anchorX: real): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("notificationCenter", anchorX);
    }

    function                 enterPrivacy(anchorX: real): void {
        if (!root.hoverAllowed() || !root.canShowHoverPanel("privacy"))
            return;
        root.activateHoverPanel("privacy", anchorX);
    }

    function                 enterRecord(anchorX: real): void {
        if (!root.hoverAllowed() || !ScreenRecorderService.isRecording)
            return;
        root.activateHoverPanel("record", anchorX);
    }

    function                 enterSystemUsage(anchorX: real): void {
        if (!root.hoverAllowed() || !root.canShowHoverPanel("systemUsage"))
            return;
        root.activateHoverPanel("systemUsage", anchorX);
    }

    function                 enterTray(menu: var, anchorX: real): void {
        if (!root.hoverAllowed() || !menu)
            return;
        root.trayMenu = menu;
        root.activateHoverPanel("tray", anchorX);
    }

    function                 enterWorkspace(id: int, toplevels: var, anchorX: real): void {
        if (!root.hoverAllowed())
            return;
        if (!toplevels || toplevels.length === 0) {
            root.leaveTrigger("workspace");
            return;
        }
        root.workspaceId        = id;
        root.workspaceToplevels = toplevels;
        root.activateHoverPanel("workspace", anchorX);
    }

    function                 hoverAllowed(): bool {
        return Configs.bar.compactNotch && root.onFocusedMonitor && !GlobalStates.hasInlineReply && !root.isTodoEditing;
    }

    function                 leaveTrigger(panelName: string): void {
        if (root.activeHoverPanel !== panelName)
            return;
        root.triggerHovered = false;
        if (!root.bodyHovered) {
            root.grace = true;
            closeTimer.restart();
        }
    }

    function                 resetTodoEditing(): void {
        GlobalStates.isEditTodoListOpen = false;
        GlobalStates.isAddTodoListOpen  = false;
    }

    function                 setBodyHovered(inside: bool): void {
        root.bodyHovered = inside;
        if (inside) {
            closeTimer.stop();
            clearHoverTimer.stop();
            root.grace = false;
        } else if (root.activeHoverPanel !== "" && !root.triggerHovered) {
            root.grace = true;
            closeTimer.restart();
        }
    }

    function                 setPanelAnchorX(panelName: string, anchorX: real): void {
        if (anchorX < 0 || root.panelAnchors[panelName] === anchorX)
            return;
        const next        = Object.assign({}, root.panelAnchors);
        next[panelName]   = anchorX;
        root.panelAnchors = next;
    }

    function                 updateMprisAnchorX(anchorX: real): void {
        if (root.activeHoverPanel === "mpris")
            root.setPanelAnchorX("mpris", anchorX);
    }

    function                 updatePrivacyAnchorX(anchorX: real): void {
        if (root.activeHoverPanel === "privacy")
            root.setPanelAnchorX("privacy", anchorX);
    }

    function                 updateRecordAnchorX(anchorX: real): void {
        if (root.activeHoverPanel === "record")
            root.setPanelAnchorX("record", anchorX);
    }

    function                 updateWorkspaceToplevels(id: int, toplevels: var): void {
        if (root.workspaceId === id)
            root.workspaceToplevels = toplevels ?? [];
    }

    onActivePanelChanged: {
        if (root.activePanel !== "") {
            panelHideTimer.stop();
            if (root.displayedPanel === "dashboard" && root.activePanel !== "dashboard")
                root.resetTodoEditing();
            root.displayedPanel = root.activePanel;
            if (root.activePanel === "mpris")
                LyricsService.syncPlayback();
        } else {
            panelHideTimer.restart();
        }
    }
    onHoverPanelShowingChanged: {
        if (root.hoverPanelShowing)
            clearHoverTimer.stop();
        else
            clearHoverTimer.restart();
    }
    onIsTodoEditingChanged: {
        if (!root.isTodoEditing && root.activeHoverPanel === "dashboard" && !root.triggerHovered && !root.bodyHovered) {
            root.grace = true;
            closeTimer.restart();
        }
    }

    Connections {

        function onCompactNotchChanged(): void {
            if (!Configs.bar.compactNotch) {
                panelHideTimer.stop();
                root.closeHoverImmediately();
                root.displayedPanel = "";
            }
        }

        target: Configs.bar
    }

    Connections {

        function onHasInlineReplyChanged(): void {
            if (!Configs.bar.compactNotch)
                return;
            if (!GlobalStates.hasInlineReply && root.activeHoverPanel === "notificationCenter" && !root.triggerHovered && !root.bodyHovered) {
                root.grace = true;
                closeTimer.restart();
            }
        }

        function onIsDashboardOpenChanged(): void {
            if (!Configs.bar.compactNotch)
                return;
            if (GlobalStates.isDashboardOpen)
                root.closeHoverImmediately();
            else
                root.resetTodoEditing();
        }

        function onIsNotificationCenterOpenChanged(): void {
            if (Configs.bar.compactNotch && GlobalStates.isNotificationCenterOpen)
                root.closeHoverImmediately();
        }

        target: GlobalStates
    }

    Timer {
        id: closeTimer

        interval: Appearance.animations.durations.normal
        onTriggered: {
            if (!root.triggerHovered && !root.bodyHovered)
                root.grace = false;
        }
    }

    Timer {
        id: clearHoverTimer

        interval: Appearance.animations.durations.expressiveDefaultSpatial
        onTriggered: {
            if (root.hoverPanelShowing)
                return;
            root.activeHoverPanel   = "";
            root.trayMenu           = null;
            root.workspaceId        = 0;
            root.workspaceToplevels = [];
        }
    }

    Timer {
        id: panelHideTimer

        interval: Appearance.animations.durations.expressiveDefaultSpatial
        onTriggered: {
            if (root.activePanel !== "")
                return;
            if (root.displayedPanel === "dashboard")
                root.resetTodoEditing();
            root.displayedPanel = "";
            GlobalStates.requestGc();
        }
    }
}
