pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property HyprlandToplevel  activeToplevel: Hyprland.activeToplevel?.wayland?.activated ? Hyprland.activeToplevel : null // qmllint disable
    readonly property string            activeWsAddress: {
        const monAddr = focusedMonitor?.activeWorkspace?.address ?? focusedMonitor?.lastIpcObject.activeWorkspace?.address ?? "";
        if (monAddr !== undefined && monAddr !== null && monAddr !== "")
            return String(monAddr);
        return workspaceAddress(focusedWorkspace) || "1";
    }
    readonly property int               activeWsId: {
        const n = parseInt(activeWsAddress, 10);
        return isNaN(n) || n <= 0 ? 1 : n;
    }
    readonly property HyprlandMonitor   focusedMonitor: Hyprland.focusedMonitor
    readonly property HyprlandWorkspace focusedWorkspace: Hyprland.focusedWorkspace
    readonly property bool              focusedWsHasFullscreen: focusedWorkspace?.hasFullscreen ?? false
    readonly property bool              hasAnyUrgentToplevel: hasUrgentToplevel(liveToplevels())
    readonly property bool              hasAnyUrgentWorkspace: {
        const list = root.workspaces.values ?? root.workspaces ?? [];
        for (let i = 0; i < list.length; i++) {
            if (list[i]?.urgent === true)
                return true;
        }
        return false;
    }
    readonly property var               monitors: Hyprland.monitors
    readonly property var               toplevels: Hyprland.toplevels
    readonly property var               toplevelsByWorkspace: {
        const acc = {};
        for (const tl of liveToplevels()) {
            const ws = toplevelWorkspaceAddress(tl);
            if (acc[ws] === undefined)
                acc[ws] = [];
            acc[ws].push(tl);
        }

        for (const ws of Object.keys(acc)) {
            const last = root.lastFocusedToplevel[ws];
            if (last === undefined)
                continue;

            const list  = acc[ws];
            const index = list.findIndex(tl => tl.address === last);
            if (index > 0)
                list.unshift(...list.splice(index, 1));
        }

        return acc;
    }
    readonly property var               workspaces: Hyprland.workspaces
    readonly property var               workspacesByAddress: {
        const acc  = {};
        const list = root.workspaces.values ?? root.workspaces ?? [];
        for (let i = 0; i < list.length; i++) {
            const ws   = list[i];
            const addr = workspaceAddress(ws);
            if (addr !== "")
                acc[addr] = ws;
        }
        return acc;
    }

    property string                     lastActiveToplevelAddress: ""
    property var                        lastFocusedToplevel: ({})
    property var                        monitorData: ({})

    signal                              configReloaded

    function                            activeWorkspaceToplevels(screen: ShellScreen): var {
        const mon = screen ? root.monitorFor(screen) : root.focusedMonitor;
        const key = mon?.activeWorkspace ? root.workspaceAddress(mon.activeWorkspace) : root.activeWsAddress;
        return root.toplevelsByWorkspace[key] ?? [];
    }

    function                            dispatch(request: string): void {
        Quickshell.execDetached({
            command: ["hyprctl", "dispatch", request]
        });
    }

    function                            hasUrgentToplevel(toplevels: var): bool {
        if (!toplevels)
            return false;
        for (let i = 0; i < toplevels.length; i++) {
            if (toplevels[i]?.urgent === true)
                return true;
        }
        return false;
    }

    function                            isToplevelFloating(toplevel: var): bool {
        return toplevel?.lastIpcObject?.floating === true;
    }

    function                            isToplevelFullscreen(toplevel: var): bool {
        if (!toplevel)
            return false;
        const ipcFs = toplevel.lastIpcObject?.fullscreen;
        return toplevel.wayland?.fullscreen === true || (ipcFs !== undefined && ipcFs !== null && ipcFs !== 0 && ipcFs !== false);
    }

    function                            isToplevelMaximizedOrFullscreen(toplevel: var): bool {
        if (!toplevel)
            return false;
        return root.isToplevelFullscreen(toplevel) || toplevel.wayland?.maximized === true;
    }

    function                            isToplevelUrgent(toplevel: var): bool {
        return toplevel?.urgent === true;
    }

    function                            isWorkspaceAddressUrgent(workspaceAddress: string): bool {
        if (workspaceAddress === "")
            return false;
        if (isWorkspaceUrgent(root.workspacesByAddress[workspaceAddress]))
            return true;
        return hasUrgentToplevel(root.toplevelsByWorkspace[workspaceAddress] ?? []);
    }

    function                            isWorkspaceUrgent(workspace: var): bool {
        return workspace?.urgent === true;
    }

    function                            monitorFor(screen: ShellScreen): HyprlandMonitor {
        return Hyprland.monitorFor(screen);
    }

    function                            rememberFocus(): void {
        const tl = Hyprland.activeToplevel;
        if (!tl?.activated)
            return;

        if (tl.address)
            root.lastActiveToplevelAddress = tl.address;

        const ws = toplevelWorkspaceAddress(tl);
        if (ws === "" || ws === undefined || root.lastFocusedToplevel[ws] === tl.address)
            return;

        const map                = Object.assign({}, root.lastFocusedToplevel);
        map[ws]                  = tl.address;
        root.lastFocusedToplevel = map;
    }

    function                            workspaceHasTiledToplevel(screen: ShellScreen): bool {
        return root.activeWorkspaceToplevels(screen).some(toplevel => !root.isToplevelFloating(toplevel));
    }

    function                            workspaceHasTilingOrMaximizedToplevel(screen: ShellScreen): bool {
        return root.activeWorkspaceToplevels(screen).some(toplevel => !root.isToplevelFloating(toplevel) || root.isToplevelMaximizedOrFullscreen(toplevel));
    }

    // Hyprland IPC also lists unmapped/hidden clients (Steam helpers, FreeRDP RAIL windows)
    // that have no wayland handle, so they can't be previewed or closed.
    function                            isLiveToplevel(toplevel: var): bool {
        if (!toplevel || !toplevel.wayland)
            return false;
        const ipc = toplevel.lastIpcObject;
        if (!ipc)
            return false;
        if (ipc.mapped === false || ipc.hidden === true)
            return false;
        return (ipc.class ?? "") !== "" || (ipc.title ?? "") !== "";
    }

    function                            liveToplevels(): var {
        return [...(root.toplevels.values ?? root.toplevels ?? [])].filter(isLiveToplevel);
    }

    function                            toplevelWorkspaceAddress(tl: var): string {
        if (!tl)
            return "";
        const objAddr = tl.workspace?.address ?? "";
        const ipcWs   = tl.lastIpcObject?.workspace;
        if (ipcWs) {
            const addr = ipcWs.address ?? ipcWs.addressable_name ?? null;
            if (addr !== undefined && addr !== null && addr !== "")
                return String(addr);
            if (ipcWs.id !== undefined && ipcWs.id !== null && ipcWs.id !== -1)
                return String(ipcWs.id);
        }
        const wname = tl.workspace?.name ?? "";
        if (wname !== "") {
            const n = parseInt(wname, 10);
            if (!isNaN(n))
                return String(n);
            return wname;
        }
        return workspaceAddress(tl.workspace);
    }

    function                            workspaceAddress(ws: var): string {
        if (!ws)
            return "";
        const addr = ws.address ?? ws.lastIpcObject?.address ?? null;
        if (addr !== undefined && addr !== null && addr !== "")
            return String(addr);
        if (ws.id !== undefined && ws.id !== null)
            return String(ws.id);
        return "";
    }

    function                            workspaceNumber(ws: var): int {
        const n = parseInt(workspaceAddress(ws), 10);
        return isNaN(n) ? -1 : n;
    }

    Connections {

        function onRawEvent(event: HyprlandEvent): void {
            const n = event.name;
            if (n.endsWith("v2"))
                return;
            if (["workspace", "moveworkspace", "activespecial", "focusedmon"].includes(n)) {
                Hyprland.refreshWorkspaces();
                Hyprland.refreshMonitors();
            } else if (["openwindow", "closewindow", "movewindow"].includes(n)) {
                Hyprland.refreshToplevels();
                Hyprland.refreshWorkspaces();
            } else if (n.includes("mon"))
                Hyprland.refreshMonitors();
            else if (n.includes("workspace"))
                Hyprland.refreshWorkspaces();
            else if (n !== "activewindow" && (n.includes("window") || n.includes("group") || ["pin", "fullscreen", "changefloatingmode", "minimize"].includes(n)))
                Hyprland.refreshToplevels();
            root.rememberFocus();
        }

        target: Hyprland
    }

    Connections {

        function onActivatedChanged(): void {
            root.rememberFocus();
        }

        target: Hyprland.activeToplevel
    }

    Instantiator {
        model: root.monitors
        delegate: QtObject {
            required property HyprlandMonitor modelData

            Component.onCompleted: {
                let data             = Object.assign({}, root.monitorData);

                data[modelData.name] = {
                    availableModes: modelData.lastIpcObject.availableModes,
                    description: modelData.description,
                    refreshRate: modelData.lastIpcObject.refreshRate,
                    resolution: modelData.width + "x" + modelData.height + "@" + modelData.lastIpcObject.refreshRate,
                    scale: modelData.scale,
                    colorManagementPreset: modelData.lastIpcObject.colorManagementPreset
                };
                root.monitorData     = data;
            }
        }
    }
}
