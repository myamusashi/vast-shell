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
    required property bool   panelHasDepth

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
    property var             panelAnchorBounds: ({})
    property var             panelAnchors: ({})
    property var             panelTriggerItems: ({})
    property var             trayMenu: null
    property bool            triggerHovered: false
    property int             workspaceId: 0
    property var             workspaceToplevels: []

    function                 activateHoverPanel(panelName: string, triggerItem: Item): void {
        closeTimer.stop();
        clearHoverTimer.stop();
        root.grace = false;
        root.setPanelAnchor(panelName, triggerItem);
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

    function                 enterAudio(triggerItem: Item): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("audio", triggerItem);
    }

    function                 enterDashboard(triggerItem: Item): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("dashboard", triggerItem);
    }

    function                 enterMpris(triggerItem: Item): void {
        if (!root.hoverAllowed() || PlayersService.active === null)
            return;
        root.activateHoverPanel("mpris", triggerItem);
    }

    function                 enterNotificationCenter(triggerItem: Item): void {
        if (!root.hoverAllowed())
            return;
        root.activateHoverPanel("notificationCenter", triggerItem);
    }

    function                 enterPrivacy(triggerItem: Item): void {
        if (!root.hoverAllowed() || !root.canShowHoverPanel("privacy"))
            return;
        root.activateHoverPanel("privacy", triggerItem);
    }

    function                 enterRecord(triggerItem: Item): void {
        if (!root.hoverAllowed() || !ScreenRecorderService.isRecording)
            return;
        root.activateHoverPanel("record", triggerItem);
    }

    function                 enterSystemUsage(triggerItem: Item): void {
        if (!root.hoverAllowed() || !root.canShowHoverPanel("systemUsage"))
            return;
        root.activateHoverPanel("systemUsage", triggerItem);
    }

    function                 enterTray(menu: var, triggerItem: Item): void {
        if (!root.hoverAllowed() || !menu)
            return;
        root.trayMenu = menu;
        root.activateHoverPanel("tray", triggerItem);
    }

    function                 enterWorkspace(id: int, toplevels: var, triggerItem: Item): void {
        if (!root.hoverAllowed())
            return;
        if (!toplevels || toplevels.length === 0) {
            root.leaveTrigger("workspace");
            return;
        }
        root.workspaceId        = id;
        root.workspaceToplevels = toplevels;
        root.activateHoverPanel("workspace", triggerItem);
    }

    function                 finishDisplayedPanelClose(): void {
        if (root.activePanel !== "" || root.displayedPanel === "")
            return;
        if (root.displayedPanel === "dashboard")
            root.resetTodoEditing();
        root.displayedPanel = "";
        GlobalStates.requestGc();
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

    function                 measureItemBounds(item: Item): var {
        if (!item || !item.visible || item.width <= 0)
            return null;
        const left   = Math.round(item.mapToItem(null, 0, 0).x); // qmllint disable
        const width  = Math.round(item.width);
        const center = Math.round(left + width * 0.5);
        return {
            left: left,
            width: width,
            centerX: center
        };
    }

    function                 resetTodoEditing(): void {
        GlobalStates.isEditTodoListOpen = false;
        GlobalStates.isAddTodoListOpen  = false;
    }

    function                 resolveCloseBounds(panelName: string): var {
        if (panelName === "")
            return null;
        const triggerItem = (root.panelTriggerItems[panelName] ?? null) as Item;
        const liveBounds  = root.measureItemBounds(triggerItem);
        if (liveBounds)
            return liveBounds;
        return root.panelAnchorBounds[panelName] ?? null;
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

    function                 setPanelAnchor(panelName: string, triggerItem: Item): void {
        if (!triggerItem)
            return;
        if (root.panelTriggerItems[panelName] !== triggerItem) {
            const nextItems        = Object.assign({}, root.panelTriggerItems);
            nextItems[panelName]   = triggerItem;
            root.panelTriggerItems = nextItems;
        }
        const bounds = root.measureItemBounds(triggerItem);
        if (!bounds)
            return;
        const previousBounds = root.panelAnchorBounds[panelName];
        if (!previousBounds || previousBounds.left !== bounds.left || previousBounds.width !== bounds.width) {
            const nextBounds       = Object.assign({}, root.panelAnchorBounds);
            nextBounds[panelName]  = bounds;
            root.panelAnchorBounds = nextBounds;
        }
        if (root.panelAnchors[panelName] !== bounds.centerX) {
            const nextAnchors      = Object.assign({}, root.panelAnchors);
            nextAnchors[panelName] = bounds.centerX;
            root.panelAnchors      = nextAnchors;
        }
    }

    function                 updateMprisAnchor(triggerItem: Item): void {
        if (root.activeHoverPanel === "mpris")
            root.setPanelAnchor("mpris", triggerItem);
    }

    function                 updatePrivacyAnchor(triggerItem: Item): void {
        if (root.activeHoverPanel === "privacy")
            root.setPanelAnchor("privacy", triggerItem);
    }

    function                 updateRecordAnchor(triggerItem: Item): void {
        if (root.activeHoverPanel === "record")
            root.setPanelAnchor("record", triggerItem);
    }

    function                 updateWorkspaceToplevels(id: int, toplevels: var): void {
        if (root.workspaceId === id)
            root.workspaceToplevels = toplevels ?? [];
    }

    onActivePanelChanged: {
        if (root.activePanel !== "") {
            if (root.displayedPanel === "dashboard" && root.activePanel !== "dashboard")
                root.resetTodoEditing();
            root.displayedPanel = root.activePanel;
            if (root.activePanel === "mpris")
                LyricsService.syncPlayback();
        } else if (!root.panelHasDepth) {
            root.finishDisplayedPanelClose();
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
    onPanelHasDepthChanged: {
        if (!root.panelHasDepth && root.activePanel === "")
            root.finishDisplayedPanelClose();
    }

    Connections {

        function onCompactNotchChanged(): void {
            if (!Configs.bar.compactNotch) {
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
}
