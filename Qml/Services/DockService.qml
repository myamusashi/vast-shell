pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

import qs.Core.Configs
import qs.Core.States
import qs.Services.Hyprland

Singleton {
    id: root

    readonly property var    activeToplevels: {
        const pinnedSet = new Set(pinnedEntries.map(entry => entry.id));

        return scopedToplevels.filter(toplevel => {
            const entryId = entryForToplevel(toplevel)?.id ?? "";
            return entryId === "" || !pinnedSet.has(entryId);
        });
    }
    readonly property int    effectiveIconSlot: Math.max(24, Math.min(Configs.dock.iconSlot, Math.max(24, Configs.dock.dockHeight - Appearance.spacing.small * 2)))
    readonly property var    entriesById: {
        const acc    = {};
        const values = DesktopEntries.applications.values ?? DesktopEntries.applications;
        for (const entry of values)
            acc[entry.id] = entry;
        return acc;
    }
    readonly property string focusedToplevelAddress: {
        if (HyprlandService.activeToplevel && HyprlandService.activeToplevel.address)
            return HyprlandService.activeToplevel.address;
        if (GlobalStates.isShellKeyboardGrabActive)
            return HyprlandService.lastActiveToplevelAddress;
        return "";
    }
    readonly property var    liveToplevelsByEntryId: {
        const acc = {};
        for (const toplevel of HyprlandService.liveToplevels()) {
            const entryId = entryForToplevel(toplevel)?.id ?? "";
            if (entryId === "")
                continue;
            if (acc[entryId] === undefined)
                acc[entryId] = [];
            acc[entryId].push(toplevel);
        }
        return acc;
    }
    readonly property real   pinnedContentWidth: pinnedEntries.length === 0 ? 0 : pinnedEntries.length * (effectiveIconSlot + Appearance.spacing.small * 2) + (pinnedEntries.length - 1) * Appearance.spacing.small
    readonly property var    pinnedEntries: {
        const ids = Configs.dock.pinnedApps ?? [];
        const out = [];
        for (const id of ids) {
            const entry = entriesById[id];
            if (entry)
                out.push(entry);
        }
        return out;
    }
    readonly property var    pinnedIds: (Configs.dock.pinnedApps ?? []).slice()
    readonly property var    runningEntryIds: {
        const ids    = [];
        const values = HyprlandService.liveToplevels();
        for (const tl of values) {
            const entry = entryForToplevel(tl);
            if (entry && !ids.includes(entry.id))
                ids.push(entry.id);
        }
        return ids;
    }
    readonly property var    scopedToplevels: {
        const list = Configs.dock.showAllWorkspaces ? HyprlandService.liveToplevels() : (HyprlandService.toplevelsByWorkspace[HyprlandService.activeWsAddress] ?? []);

        return [...list].sort((a, b) => windowAddressKey(a) - windowAddressKey(b));
    }
    readonly property var    scopedToplevelsByEntryId: {
        const acc = {};
        for (const toplevel of scopedToplevels) {
            const entryId = entryForToplevel(toplevel)?.id ?? "";
            if (entryId === "")
                continue;
            if (acc[entryId] === undefined)
                acc[entryId] = [];
            acc[entryId].push(toplevel);
        }
        return acc;
    }
    readonly property real   workspaceContentWidth: activeToplevels.length === 0 ? 0 : activeToplevels.length * (effectiveIconSlot + Appearance.spacing.small * 2) + (activeToplevels.length - 1) * Appearance.spacing.small

    function                 activatePinned(entry: var): void {
        const scoped = scopedToplevelsForEntry(entry.id);
        for (const toplevel of scoped) {
            if (HyprlandService.isToplevelUrgent(toplevel)) {
                focusToplevel(toplevel);
                return;
            }
        }
        if (!Configs.dock.showAllWorkspaces) {
            const allForEntry = liveToplevelsByEntryId[entry.id] ?? [];
            for (const toplevel of allForEntry) {
                if (HyprlandService.isToplevelUrgent(toplevel)) {
                    focusToplevel(toplevel);
                    return;
                }
            }
        }
        if (scoped.length > 0) {
            focusToplevel(scoped[0]);
            return;
        }
        if (!Configs.dock.showAllWorkspaces) {
            const allForEntry = liveToplevelsByEntryId[entry.id] ?? [];
            if (allForEntry.length > 0) {
                focusToplevel(allForEntry[0]);
                return;
            }
        }
        launchEntry(entry);
    }

    function                 closeAllWindows(entryId: string): void {
        for (const toplevel of HyprlandService.liveToplevels()) {
            if (entryForToplevel(toplevel)?.id === entryId)
                toplevel?.wayland?.close();
        }
    }

    function                 closeToplevel(toplevel: var): void {
        toplevel?.wayland?.close();
    }

    function                 contentLength(availableWidth: real): real {
        const spacing      = Appearance.spacing.small;
        const toggleWidth  = effectiveIconSlot + spacing * 2;
        const contentWidth = pinnedContentWidth + workspaceContentWidth + toggleWidth + Appearance.margin.small * 2 + 2;
        return Math.min(availableWidth, contentWidth);
    }

    function                 entryForToplevel(toplevel: var): DesktopEntry {
        return DesktopEntries.heuristicLookup(toplevel?.lastIpcObject?.class ?? "");
    }

    function                 focusToplevel(toplevel: var): void {
        const workspaceNumber = WorkspacesState.wsNumber(toplevel?.workspace);
        if (workspaceNumber > 0)
            WorkspacesState.switchWorkspace(workspaceNumber);
        toplevel?.wayland?.activate();
    }

    function                 hasUrgentToplevelForEntry(entryId: string): bool {
        if (entryId === "")
            return false;
        const list = Configs.dock.showAllWorkspaces ? scopedToplevelsForEntry(entryId) : (liveToplevelsByEntryId[entryId] ?? []);
        return HyprlandService.hasUrgentToplevel(list);
    }

    function                 isToplevelFloating(toplevel: var): bool {
        return HyprlandService.isToplevelFloating(toplevel);
    }

    function                 isToplevelFullscreen(toplevel: var): bool {
        return HyprlandService.isToplevelFullscreen(toplevel);
    }

    function                 launchEntry(entry: var): void {
        LauncherService.launch(entry);
    }

    function                 normalizedAddress(address: string): string {
        if (!address)
            return "";
        return address.startsWith("0x") ? address : ("0x" + address);
    }

    function                 reorderPinned(entryId: string, targetIndex: int): void {
        const current   = (Configs.dock.pinnedApps ?? []).slice();
        const fromIndex = current.indexOf(entryId);
        if (fromIndex < 0)
            return;

        const validIds = pinnedEntries.map(entry => entry.id);
        if (validIds.length === 0)
            return;

        const clampedTarget = Math.max(0, Math.min(targetIndex, validIds.length - 1));
        const targetId      = validIds[clampedTarget];
        if (!targetId || targetId === entryId)
            return;

        const targetRawIndex = current.indexOf(targetId);
        if (targetRawIndex < 0)
            return;

        current.splice(fromIndex, 1);
        current.splice(targetRawIndex, 0, entryId);
        Configs.dock.pinnedApps = current;
    }

    function                 scopedToplevelsForEntry(entryId: string): var {
        if (entryId === "")
            return [];
        return scopedToplevelsByEntryId[entryId] ?? [];
    }

    function                 setReservedBottomSpace(value: real): void {
        GlobalStates.reservedBottomSpace = value;
    }

    function                 toggleFloating(toplevel: var): void {
        const address = normalizedAddress(toplevel?.address ?? "");
        if (address === "")
            return;
        HyprlandService.dispatch(`hl.dsp.window.float({ window = "address:${address}", action = "toggle" })`);
        Hyprland.refreshToplevels();
    }

    function                 toggleFullscreen(toplevel: var): void {
        const address = normalizedAddress(toplevel?.address ?? "");
        if (address !== "") {
            HyprlandService.dispatch(`hl.dsp.window.fullscreen({ window = "address:${address}", action = "toggle", mode = "fullscreen" })`);
            Hyprland.refreshToplevels();
            return;
        }
        if (toplevel?.wayland)
            toplevel.wayland.fullscreen = !toplevel.wayland.fullscreen;
    }

    function                 togglePin(entryId: string): void {
        const current           = Configs.dock.pinnedApps ?? [];
        const next              = current.includes(entryId) ? current.filter(id => id !== entryId) : [...current, entryId];
        Configs.dock.pinnedApps = next;
    }

    function                 windowAddressKey(toplevel: var): int {
        const parsed = parseInt(toplevel?.address ?? "", 16);

        return isNaN(parsed) ? 0 : parsed;
    }
}
