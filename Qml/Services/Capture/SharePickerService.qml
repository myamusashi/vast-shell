pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Vast.Portal

import qs.Core.Utils
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme

Singleton {
    id: root

    readonly property bool   dialogActive: SharePickerManager.hasPendingRequest && !root.regionSelectionActive
    readonly property bool   hasPendingRequest: SharePickerManager.hasPendingRequest
    readonly property bool   regionOverlayActive: SharePickerManager.hasPendingRequest && root.regionSelectionActive
    readonly property var    resolvedOutputs: {
        const portalOutputs = SharePickerManager.outputs ?? [];
        const screens       = Quickshell.screens ?? [];
        if (portalOutputs.length > 0) {
            return portalOutputs.map(output => ({
                        name: output.name ?? "",
                        x: output.x ?? 0,
                        y: output.y ?? 0,
                        width: output.width ?? 0,
                        height: output.height ?? 0,
                        screen: screens.find(candidate => candidate.name === output.name) ?? null
                    }));
        }
        return screens.map(screen => ({
                    name: screen.name,
                    x: screen.x,
                    y: screen.y,
                    width: screen.width,
                    height: screen.height,
                    screen: screen
                }));
    }
    readonly property string selectedOutputName: {
        if (root.selectedTarget?.kind === "screen")
            return root.selectedTarget.outputName ?? "";
        return "";
    }
    readonly property int    selectedWindowHandle: {
        if (root.selectedTarget?.kind === "window")
            return root.selectedTarget.handleLo ?? -1;
        return -1;
    }
    readonly property string selectedWorkspaceKey: {
        if (root.selectedTarget?.kind === "workspace")
            return `${root.selectedTarget.trackerId ?? "0"}:${root.selectedTarget.workspaceName ?? ""}`;
        return "";
    }
    readonly property string wallpaperUrl: {
        const sourcePath = ColorsService.wallpaperSource;
        if (!sourcePath)
            return "";
        return sourcePath.startsWith("file://") ? sourcePath : "file://" + sourcePath;
    }
    readonly property var    windowEntries: SharePickerManager.windows ?? []
    readonly property var    workspaceEntries: SharePickerManager.workspaces ?? []
    readonly property bool   workspacesSupported: SharePickerManager.workspacesSupported

    property int             activeTab: 0
    property bool            allowToken: false
    property bool            regionSelectionActive: false
    property var             selectedTarget: null

    function                 cancel(): void {
        SharePickerManager.cancel();
    }

    function                 cancelRegionSelection(): void {
        root.regionSelectionActive = false;
    }

    function                 computeDesktopLayout(toplevels: var, monitorX: real, monitorY: real, monitorWidth: real, monitorHeight: real): var {
        const rawList      = toplevels ?? [];
        const viewWidth    = monitorWidth > 0 ? monitorWidth : 1920;
        const viewHeight   = monitorHeight > 0 ? monitorHeight : 1080;
        const withGeometry = [];
        const overlapping  = [];

        for (let index = 0; index < rawList.length; ++index) {
            const toplevel = rawList[index];
            if (!toplevel)
                continue;
            const ipc  = toplevel.lastIpcObject;
            const at   = ipc?.at;
            const size = ipc?.size;
            if (!at || !size || size[0] <= 0 || size[1] <= 0)
                continue;

            const localX      = at[0] - monitorX;
            const localY      = at[1] - monitorY;
            const localWidth  = size[0];
            const localHeight = size[1];
            const entry       = {
                toplevel: toplevel,
                floating: ipc?.floating === true,
                localX: localX,
                localY: localY,
                localWidth: localWidth,
                localHeight: localHeight
            };
            withGeometry.push(entry);

            if (localX + localWidth > 0 && localY + localHeight > 0 && localX < viewWidth && localY < viewHeight)
                overlapping.push(entry);
        }

        const sortByLayer = (first, second) => {
            if (first.floating !== second.floating)
                return first.floating ? 1 : -1;
            return 0;
        };

        if (overlapping.length > 0) {
            overlapping.sort(sortByLayer);
            return {
                originX: 0,
                originY: 0,
                spanWidth: viewWidth,
                spanHeight: viewHeight,
                items: overlapping.slice(0, 8)
            };
        }

        if (withGeometry.length === 0) {
            return {
                originX: 0,
                originY: 0,
                spanWidth: viewWidth,
                spanHeight: viewHeight,
                items: []
            };
        }

        // Fallback for inactive scrolling workspaces whose windows all sit
        // outside [0, viewWidth] x [0, viewHeight]: fit their union bounds.
        let minX = Infinity;
        let minY = Infinity;
        let maxX = -Infinity;
        let maxY = -Infinity;
        for (let index = 0; index < withGeometry.length; ++index) {
            const entry = withGeometry[index];
            minX        = Math.min(minX, entry.localX);
            minY        = Math.min(minY, entry.localY);
            maxX        = Math.max(maxX, entry.localX + entry.localWidth);
            maxY        = Math.max(maxY, entry.localY + entry.localHeight);
        }

        const originY = minY < 0 ? minY : 0;
        withGeometry.sort(sortByLayer);
        return {
            originX: minX,
            originY: originY,
            spanWidth: Math.max(viewWidth, maxX - minX),
            spanHeight: Math.max(viewHeight, maxY - originY),
            items: withGeometry.slice(0, 8)
        };
    }

    function                 confirmCurrentAction(): void {
        if (root.activeTab === 3) {
            root.openRegionSelection();
            return;
        }
        if (root.selectedTarget !== null)
            root.confirmTarget(root.selectedTarget);
    }

    function                 confirmRegion(outputName: string, regionX: int, regionY: int, regionWidth: int, regionHeight: int): void {
        if (ScreenRecorderService.isRecording) {
            ScreenRecorderService.setActiveTarget({
                kind: "region",
                outputName: outputName,
                regionX: regionX,
                regionY: regionY,
                regionWidth: regionWidth,
                regionHeight: regionHeight
            });
        }
        SharePickerManager.selectRegion(outputName, regionX, regionY, regionWidth, regionHeight, root.allowToken);
        if (SharePickerManager.hasPendingRequest)
            root.regionSelectionActive = false;
    }

    function                 confirmTarget(target: var): void {
        if (!target)
            return;
        if (ScreenRecorderService.isRecording)
            ScreenRecorderService.setActiveTarget(target);
        if (target.kind === "screen")
            SharePickerManager.selectScreen(target.outputName ?? "", root.allowToken);
        else if (target.kind === "workspace")
            SharePickerManager.selectWorkspace(target.trackerId ?? "0", target.workspaceName ?? "", root.allowToken);
        else if (target.kind === "window")
            SharePickerManager.selectWindow(target.handleLo ?? 0, root.allowToken);
    }

    function                 filterWindows(query: string): var {
        const trimmed = (query ?? "").trim().toLowerCase();
        const list    = root.windowEntries;
        if (trimmed === "")
            return list;
        return list.filter(entry => {
            const title       = (entry.title ?? "").toLowerCase();
            const windowClass = (entry.windowClass ?? "").toLowerCase();
            return title.includes(trimmed) || windowClass.includes(trimmed);
        });
    }

    function                 findHyprlandWorkspace(workspaceName: string): var {
        const list = HyprlandService.workspaces?.values ?? HyprlandService.workspaces ?? [];
        for (let index = 0; index < list.length; ++index) {
            const candidate = list[index];
            if (!candidate)
                continue;
            if (candidate.name === workspaceName || String(candidate.id) === workspaceName)
                return candidate;
        }
        return null;
    }

    function                 findMatchingToplevel(addressHex: string, windowClass: string, title: string): var {
        const normalizedHex = (addressHex ?? "").replace(/^0x/i, "").toLowerCase();
        const toplevels     = HyprlandService.liveToplevels();

        if (normalizedHex !== "") {
            for (let index = 0; index < toplevels.length; ++index) {
                const candidate    = toplevels[index];
                const candidateHex = (candidate?.address ?? "").replace(/^0x/i, "").toLowerCase();
                if (candidateHex === normalizedHex)
                    return candidate;
            }
        }

        const targetClass = (windowClass ?? "").toLowerCase();
        const targetTitle = title ?? "";
        for (let index = 0; index < toplevels.length; ++index) {
            const candidate      = toplevels[index];
            const candidateClass = (candidate?.lastIpcObject?.class ?? candidate?.wayland?.appId ?? "").toLowerCase();
            const candidateTitle = candidate?.title ?? candidate?.lastIpcObject?.title ?? "";
            if (targetClass !== "" && candidateClass === targetClass && candidateTitle === targetTitle)
                return candidate;
        }

        for (let index = 0; index < toplevels.length; ++index) {
            const candidate      = toplevels[index];
            const candidateClass = (candidate?.lastIpcObject?.class ?? candidate?.wayland?.appId ?? "").toLowerCase();
            if (targetClass !== "" && candidateClass === targetClass)
                return candidate;
        }

        return null;
    }

    function                 findScreenForOutputs(outputs: var, hyprWorkspace: var): ShellScreen {
        const screens      = Quickshell.screens ?? [];
        const entryOutputs = outputs ?? [];
        for (let index = 0; index < entryOutputs.length; ++index) {
            const matched = screens.find(screen => screen.name === entryOutputs[index]);
            if (matched)
                return matched;
        }
        const monitorName = hyprWorkspace?.monitor?.name ?? "";
        if (monitorName !== "") {
            const matched = screens.find(screen => screen.name === monitorName);
            if (matched)
                return matched;
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function                 findScreenForTarget(target: var, hyprWorkspace: var): ShellScreen {
        const screens = Quickshell.screens ?? [];
        if (target?.outputName) {
            const direct = screens.find(screen => screen.name === target.outputName);
            if (direct)
                return direct;
        }
        return root.findScreenForOutputs(target?.outputs ?? [], hyprWorkspace);
    }

    function                 openRegionSelection(): void {
        root.regionSelectionActive = true;
    }

    function                 resolveWindowIconPath(matchedToplevel: var, windowClass: string): string {
        if (matchedToplevel) {
            const entry = DockService.entryForToplevel(matchedToplevel);
            if (entry?.icon)
                return Quickshell.iconPath(entry.icon, "application-x-executable");
            const fromToplevel = IconUtils.iconForToplevel(matchedToplevel);
            if (fromToplevel !== "")
                return fromToplevel;
        }
        if (windowClass !== "")
            return IconUtils.iconForId(windowClass);
        return Quickshell.iconPath("application-x-executable");
    }

    function                 setActiveTab(tabIndex: int): void {
        root.activeTab      = tabIndex;
        root.selectedTarget = null;
    }

    function                 setAllowToken(enabled: bool): void {
        root.allowToken = enabled;
    }

    function                 setSelectedTarget(target: var): void {
        root.selectedTarget = target;
    }

    function                 targetIcon(target: var): string {
        const kind = target?.kind ?? "";
        if (kind === "screen")
            return "monitor";
        if (kind === "workspace")
            return "workspaces";
        if (kind === "window")
            return "web_asset";
        if (kind === "region")
            return "crop";
        return "screen_record";
    }

    function                 targetLabel(target: var): string {
        if (!target)
            return qsTr("Portal Recording");
        if (target.kind === "screen")
            return target.outputName || qsTr("Monitor");
        if (target.kind === "workspace")
            return qsTr("Workspace %1").arg(target.workspaceName ?? "");
        if (target.kind === "window")
            return target.windowTitle || target.windowClass || qsTr("Window");
        if (target.kind === "region")
            return `${target.outputName ?? ""} • ${target.regionWidth ?? 0}×${target.regionHeight ?? 0}`;
        return qsTr("Recording");
    }

    function                 toplevelsForMonitor(outputName: string, hyprMonitor: var): var {
        if (!outputName)
            return [];
        const activeAddress = OverviewService.monitorActiveWorkspaceAddress(hyprMonitor, false);
        const grouped       = OverviewService.monitorToplevelsByWorkspace(outputName);
        return grouped[activeAddress] ?? [];
    }

    function                 toplevelsForWorkspace(workspaceName: string, hyprWorkspace: var): var {
        const byWorkspace = HyprlandService.toplevelsByWorkspace ?? ({});
        const addressKey  = hyprWorkspace ? HyprlandService.workspaceAddress(hyprWorkspace) : "";
        if (addressKey !== "" && byWorkspace[addressKey] !== undefined)
            return byWorkspace[addressKey];
        if (workspaceName !== "" && byWorkspace[workspaceName] !== undefined)
            return byWorkspace[workspaceName];
        return [];
    }

    Connections {

        function onRequestClosed(): void {
            root.regionSelectionActive = false;
            root.selectedTarget        = null;
        }

        function onRequestOpened(): void {
            root.allowToken            = SharePickerManager.allowTokenByDefault;
            root.regionSelectionActive = false;
            root.selectedTarget        = null;
            root.activeTab             = 0;
            Hyprland.refreshMonitors();
            Hyprland.refreshWorkspaces();
            Hyprland.refreshToplevels();
        }

        target: SharePickerManager
    }
}
