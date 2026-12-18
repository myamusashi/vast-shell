pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

import qs.Core.Configs
import qs.Core.States
import qs.Services.Hyprland
import qs.Services.Theme

Singleton {
    id: root

    readonly property color color: Qt.alpha(ColorsService.m3Colors.m3Background, Configs.overview.alpha)
    readonly property bool  isFeatureEnabled: Configs.overview.enabled
    readonly property bool  isOpen: isFeatureEnabled && GlobalStates.isOverviewOpen

    property bool           isSwitchingMonitor: false
    property string         openedMonitorName: ""
    property bool           surfaceMapped: false

    function                activateToplevel(toplevel: var, fallbackWorkspaceAddress: string): void {
        if (!toplevel)
            return;
        const workspaceAddress = HyprlandService.toplevelWorkspaceAddress(toplevel) || fallbackWorkspaceAddress;
        const address          = root.normalizedAddress(toplevel.address ?? "");
        if (workspaceAddress !== "")
            HyprlandService.dispatch(`hl.dsp.focus({ workspace = ${workspaceAddress} })`);
        if (address !== "")
            HyprlandService.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
        else
            toplevel.wayland?.activate();
        GlobalStates.closePanel("overview");
    }

    function                activateWorkspaceAndClose(workspaceAddress: string, monitorName: string): void {
        if (workspaceAddress === "")
            return;
        if (!Configs.generals.followFocusMonitor && monitorName !== "")
            HyprlandService.dispatch(`hl.dsp.focus({ monitor = ${JSON.stringify(monitorName)} })`);
        HyprlandService.dispatch(`hl.dsp.focus({ workspace = ${workspaceAddress} })`);
        GlobalStates.closePanel("overview");
    }

    function                commitLockedWindowMove(panelState: var, targetWorkspaceAddress: string): void {
        const locked = panelState.lockedToplevel;
        if (!locked)
            return;
        const sourceWorkspaceAddress = HyprlandService.toplevelWorkspaceAddress(locked) || panelState.selectedWorkspaceAddress;
        const lockedAddress          = locked.address ?? "";
        panelState.lockedToplevel    = null;
        if (targetWorkspaceAddress === "" || targetWorkspaceAddress === sourceWorkspaceAddress) {
            if (Configs.overview.followActiveWorkspace) {
                const activeAddress                 = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
                panelState.selectedWorkspaceAddress = activeAddress;
            }
            panelState.focusedCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.selectedWorkspaceAddress, panelState.nextWorkspaceAddress);
            if (panelState.workspaceToplevels.length > 0 && panelState.inputMode === "keyboard") {
                const existingIndex = root.findToplevelIndexByAddress(panelState.workspaceToplevels, lockedAddress);
                if (existingIndex >= 0)
                    panelState.focusedWindowIndex = existingIndex;
                else
                    panelState.focusedWindowIndex = Math.min(panelState.focusedWindowIndex, panelState.workspaceToplevels.length - 1);
                panelState.activeFocusZone = "grid";
            }
            return;
        }
        if (Configs.overview.followActiveWorkspace) {
            const activeAddress                    = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
            panelState.pendingFocusedWindowAddress = activeAddress === targetWorkspaceAddress ? lockedAddress : "";
            panelState.selectedWorkspaceAddress    = activeAddress;
            panelState.focusedCardIndex            = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, activeAddress, panelState.nextWorkspaceAddress);
            panelState.activeFocusZone             = "cards";
        } else {
            panelState.pendingFocusedWindowAddress = lockedAddress;
            panelState.selectedWorkspaceAddress    = targetWorkspaceAddress;
            panelState.focusedCardIndex            = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, targetWorkspaceAddress, panelState.nextWorkspaceAddress);
            panelState.activeFocusZone             = "cards";
        }
        root.moveToplevelToWorkspace(locked, targetWorkspaceAddress);
    }

    function                computeGridMetrics(count: int, availableWidth: real, availableHeight: real, cardAspectRatio: real, cardSpacing: int): var {
        if (count <= 0) {
            return {
                columns: 1,
                rows: 1,
                cellWidth: 320,
                cellHeight: 200
            };
        }
        const boundedWidth  = Math.max(320, availableWidth);
        const boundedHeight = Math.max(220, availableHeight);
        const maxColumns    = Math.min(count, 4);
        let bestColumns     = 1;
        let bestWidth       = 200;
        let bestHeight      = 140;
        let bestArea        = 0;

        for (let columns = 1; columns <= maxColumns; columns++) {
            const rows      = Math.ceil(count / columns);
            const maxWidth  = (boundedWidth - (columns - 1) * cardSpacing) / columns;
            const maxHeight = (boundedHeight - (rows - 1) * cardSpacing) / rows;
            let cellWidth   = Math.min(maxWidth, maxHeight * cardAspectRatio, 460);
            let cellHeight  = cellWidth / cardAspectRatio;
            if (cellHeight > maxHeight) {
                cellHeight = maxHeight;
                cellWidth  = cellHeight * cardAspectRatio;
            }
            const area = cellWidth * cellHeight;
            if (area > bestArea) {
                bestArea    = area;
                bestColumns = columns;
                bestWidth   = Math.floor(cellWidth);
                bestHeight  = Math.floor(cellHeight);
            }
        }

        return {
            columns: bestColumns,
            rows: Math.ceil(count / bestColumns),
            cellWidth: Math.max(180, bestWidth),
            cellHeight: Math.max(120, bestHeight)
        };
    }

    function                createNewWorkspace(panelState: var): void {
        const targetAddress = panelState.nextWorkspaceAddress;
        if (targetAddress === "")
            return;
        if (!Configs.generals.followFocusMonitor && panelState.modelData.name !== "")
            HyprlandService.dispatch(`hl.dsp.focus({ monitor = ${JSON.stringify(panelState.modelData.name)} })`);
        HyprlandService.dispatch(`hl.dsp.focus({ workspace = ${targetAddress} })`);
        if (Configs.overview.closeOnNewWorkspace) {
            GlobalStates.closePanel("overview");
        } else {
            panelState.selectedWorkspaceAddress = targetAddress;
            Hyprland.refreshWorkspaces();
            Hyprland.refreshMonitors();
        }
    }

    function                ensureCardVisible(flickable: var, repeater: var, trailingCard: var, index: int): void {
        if (!flickable || !repeater || flickable.width <= 0)
            return;
        const targetCard = index >= 0 && index < repeater.count ? repeater.itemAt(index) : (index === repeater.count ? trailingCard : null);
        if (!targetCard || targetCard.width <= 0)
            return;
        const maxContentX = Math.max(0, flickable.contentWidth - flickable.width);
        const leftEdge    = targetCard.x;
        const rightEdge   = targetCard.x + targetCard.width;
        if (leftEdge < flickable.contentX)
            flickable.contentX = Math.max(0, Math.min(maxContentX, leftEdge));
        else if (rightEdge > flickable.contentX + flickable.width)
            flickable.contentX = Math.max(0, Math.min(maxContentX, rightEdge - flickable.width));
    }

    function                findToplevelIndexByAddress(toplevels: var, windowAddress: string): int {
        if (!toplevels || windowAddress === "")
            return -1;
        for (let i = 0; i < toplevels.length; i++) {
            if ((toplevels[i]?.address ?? "") === windowAddress)
                return i;
        }
        return -1;
    }

    function                findWorkspaceCardIndex(workspaceList: var, workspaceAddress: string, nextAddress: string): int {
        for (let i = 0; i < workspaceList.length; i++) {
            if (workspaceList[i].address === workspaceAddress)
                return i;
        }
        return workspaceAddress === nextAddress ? workspaceList.length : 0;
    }

    function                handleKeyPress(panelState: var, eventKey: int, eventModifiers: int, gridColumns: int, gridRows: int): bool {
        if (!panelState.isTargetMonitor || !root.isOpen)
            return false;

        const hasShift            = (eventModifiers & Qt.ShiftModifier) !== 0;
        const hasNonShiftModifier = (eventModifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0;
        const isLeft              = eventKey === Qt.Key_Left || (!hasNonShiftModifier && eventKey === Qt.Key_H);
        const isRight             = eventKey === Qt.Key_Right || (!hasNonShiftModifier && eventKey === Qt.Key_L);
        const isUp                = eventKey === Qt.Key_Up || (!hasNonShiftModifier && eventKey === Qt.Key_K);
        const isDown              = eventKey === Qt.Key_Down || (!hasNonShiftModifier && eventKey === Qt.Key_J);
        const isConfirm           = eventKey === Qt.Key_Return || eventKey === Qt.Key_Enter;
        const isLockKey           = !hasNonShiftModifier && (eventKey === Qt.Key_Space || eventKey === Qt.Key_M);

        if (panelState.lockedToplevel !== null) {
            if (eventKey === Qt.Key_Escape || isLockKey || isUp) {
                panelState.inputMode = "keyboard";
                root.unlockToplevel(panelState, true);
                return true;
            }
            if (isLeft) {
                panelState.inputMode               = "keyboard";
                panelState.hoveredWorkspaceAddress = "";
                panelState.hoveredWindowAddress    = "";
                panelState.focusedCardIndex        = Math.max(0, panelState.focusedCardIndex - 1);
                return true;
            }
            if (isRight) {
                panelState.inputMode               = "keyboard";
                panelState.hoveredWorkspaceAddress = "";
                panelState.hoveredWindowAddress    = "";
                panelState.focusedCardIndex        = Math.min(panelState.monitorWorkspaces.length, panelState.focusedCardIndex + 1);
                return true;
            }
            if (isDown) {
                panelState.inputMode = "keyboard";
                return true;
            }
            if (isConfirm) {
                panelState.inputMode = "keyboard";
                const targetAddress  = root.workspaceAddressForCardIndex(panelState, panelState.focusedCardIndex);
                root.commitLockedWindowMove(panelState, targetAddress);
                return true;
            }
            if (!hasNonShiftModifier && eventKey >= Qt.Key_1 && eventKey <= Qt.Key_9) {
                panelState.inputMode = "keyboard";
                const digitAddress   = String(eventKey - Qt.Key_0);
                if (root.hasWorkspaceAddress(panelState.monitorWorkspaces, digitAddress) || panelState.nextWorkspaceAddress === digitAddress)
                    root.commitLockedWindowMove(panelState, digitAddress);
                return true;
            }
            return false;
        }

        if (eventKey === Qt.Key_Escape) {
            GlobalStates.closePanel("overview");
            return true;
        }

        if (isLeft || isRight || isUp || isDown) {
            panelState.inputMode                   = "keyboard";
            panelState.hoveredWorkspaceAddress     = "";
            panelState.hoveredWindowAddress        = "";
            panelState.pendingFocusedWindowAddress = "";
        }

        if (panelState.activeFocusZone === "cards") {
            const maxCardIndex = panelState.monitorWorkspaces.length;
            if (isLeft) {
                panelState.focusedCardIndex = Math.max(0, panelState.focusedCardIndex - 1);
                root.syncSelectedWorkspaceToFocusedCard(panelState);
                return true;
            }
            if (isRight) {
                panelState.focusedCardIndex = Math.min(maxCardIndex, panelState.focusedCardIndex + 1);
                root.syncSelectedWorkspaceToFocusedCard(panelState);
                return true;
            }
            if (isUp) {
                if (panelState.workspaceToplevels.length > 0) {
                    panelState.activeFocusZone    = "grid";
                    const bottomRowStart          = Math.max(0, (gridRows - 1) * gridColumns);
                    panelState.focusedWindowIndex = Math.min(panelState.workspaceToplevels.length - 1, bottomRowStart);
                }
                return true;
            }
            if (isConfirm) {
                if (panelState.focusedCardIndex === maxCardIndex)
                    root.createNewWorkspace(panelState);
                else
                    root.activateWorkspaceAndClose(panelState.selectedWorkspaceAddress, panelState.modelData.name);
                return true;
            }
            return false;
        }

        if (panelState.activeFocusZone === "grid") {
            const windowCount = panelState.workspaceToplevels.length;
            if (windowCount === 0) {
                panelState.activeFocusZone = "cards";
                return false;
            }
            if (isLockKey) {
                panelState.inputMode = "keyboard";
                root.lockToplevel(panelState, panelState.workspaceToplevels[panelState.focusedWindowIndex], panelState.focusedWindowIndex);
                return true;
            }
            if (hasShift && isLeft)
                return root.moveFocusedWindowByStep(panelState, -1);
            if (hasShift && isRight)
                return root.moveFocusedWindowByStep(panelState, 1);

            const columns = Math.max(1, gridColumns);
            if (isLeft) {
                panelState.focusedWindowIndex = Math.max(0, panelState.focusedWindowIndex - 1);
                return true;
            }
            if (isRight) {
                panelState.focusedWindowIndex = Math.min(windowCount - 1, panelState.focusedWindowIndex + 1);
                return true;
            }
            if (isUp) {
                if (panelState.focusedWindowIndex - columns >= 0)
                    panelState.focusedWindowIndex -= columns;
                return true;
            }
            if (isDown) {
                const currentRow = Math.floor(panelState.focusedWindowIndex / columns);
                const bottomRow  = Math.max(0, gridRows - 1);
                if (currentRow < bottomRow) {
                    panelState.focusedWindowIndex = Math.min(windowCount - 1, panelState.focusedWindowIndex + columns);
                } else {
                    panelState.activeFocusZone  = "cards";
                    panelState.focusedCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.effectiveWorkspaceAddress, panelState.nextWorkspaceAddress);
                }
                return true;
            }
            if (isConfirm) {
                root.activateToplevel(panelState.workspaceToplevels[panelState.focusedWindowIndex], panelState.effectiveWorkspaceAddress);
                return true;
            }
        }
        return false;
    }

    function                hasExceededDragThreshold(currentPoint: point, pressPoint: point, threshold: real): bool {
        return Math.hypot(currentPoint.x - pressPoint.x, currentPoint.y - pressPoint.y) >= threshold;
    }

    function                hasWorkspaceAddress(workspaceList: var, workspaceAddress: string): bool {
        for (let i = 0; i < workspaceList.length; i++) {
            if (workspaceList[i].address === workspaceAddress)
                return true;
        }
        return false;
    }

    function                isTargetMonitor(monitorName: string): bool {
        return Configs.generals.followFocusMonitor ? (monitorName === (HyprlandService.focusedMonitor?.name ?? "")) : (monitorName === root.openedMonitorName);
    }

    function                keyboardMoveTargetWorkspaceAddress(panelState: var): string {
        if (!panelState.lockedToplevel)
            return "";
        const targetAddress = root.workspaceAddressForCardIndex(panelState, panelState.focusedCardIndex);
        const sourceAddress = HyprlandService.toplevelWorkspaceAddress(panelState.lockedToplevel) || panelState.selectedWorkspaceAddress;
        return (targetAddress !== "" && targetAddress !== sourceAddress) ? targetAddress : "";
    }

    function                lockToplevel(panelState: var, toplevel: var, cardIndex: int): void {
        if (!toplevel)
            return;
        panelState.hoveredWorkspaceAddress     = "";
        panelState.hoveredWindowAddress        = "";
        panelState.pendingFocusedWindowAddress = "";
        if (cardIndex >= 0)
            panelState.focusedWindowIndex = cardIndex;
        panelState.lockedToplevel   = toplevel;
        panelState.activeFocusZone  = "cards";
        panelState.focusedCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.selectedWorkspaceAddress, panelState.nextWorkspaceAddress);
    }

    function                miniTileMetrics(ipc: var, index: int, monitorX: real, monitorY: real, monitorWidth: real, monitorHeight: real): var {
        const normalizedHeight = (monitorHeight > 0 && ipc?.size) ? Math.max(0.18, Math.min(1.0, ipc.size[1] / monitorHeight)) : 0.45;
        const normalizedWidth  = (monitorWidth > 0 && ipc?.size) ? Math.max(0.16, Math.min(1.0, ipc.size[0] / monitorWidth)) : 0.45;
        const normalizedX      = (monitorWidth > 0 && ipc?.at) ? Math.max(0.0, Math.min(1.0 - normalizedWidth, (ipc.at[0] - monitorX) / monitorWidth)) : ((index % 2) * 0.45);
        const normalizedY      = (monitorHeight > 0 && ipc?.at) ? Math.max(0.0, Math.min(1.0 - normalizedHeight, (ipc.at[1] - monitorY) / monitorHeight)) : (Math.floor(index / 2) * 0.35);
        return {
            height: normalizedHeight,
            width: normalizedWidth,
            x: normalizedX,
            y: normalizedY
        };
    }

    function                monitorActiveWorkspaceAddress(hyprMonitor: var, targetMonitor: bool): string {
        const ipcActive     = hyprMonitor?.lastIpcObject?.activeWorkspace;
        const ipcAddress    = ipcActive?.address ?? (ipcActive?.id !== undefined && ipcActive?.id !== null ? ipcActive.id : "");
        const activeAddress = HyprlandService.workspaceAddress(hyprMonitor?.activeWorkspace) || String(ipcAddress);
        if (activeAddress !== "" && !activeAddress.startsWith("special:"))
            return activeAddress;
        return targetMonitor ? HyprlandService.activeWsAddress : "1";
    }

    function                monitorToplevelsByWorkspace(monitorName: string): var {
        const rawList = HyprlandService.toplevels.values ?? HyprlandService.toplevels ?? [];
        const grouped = {};

        for (let i = 0; i < rawList.length; i++) {
            const toplevel = rawList[i];
            if (!toplevel || !toplevel.wayland)
                continue;
            const workspaceAddress = HyprlandService.toplevelWorkspaceAddress(toplevel);
            if (workspaceAddress === "" || workspaceAddress.startsWith("special:"))
                continue;
            const toplevelMonitor = toplevel.monitor?.name ?? toplevel.workspace?.monitor?.name ?? monitorName;
            if (toplevelMonitor !== monitorName)
                continue;
            const ipc = toplevel.lastIpcObject;
            if (ipc?.mapped === false || ipc?.hidden === true)
                continue;
            if (grouped[workspaceAddress] === undefined)
                grouped[workspaceAddress] = [];
            grouped[workspaceAddress].push(toplevel);
        }

        const keys = Object.keys(grouped);
        for (let i = 0; i < keys.length; i++)
            grouped[keys[i]].sort((first, second) => DockService.windowAddressKey(first) - DockService.windowAddressKey(second));

        return grouped;
    }

    function                monitorWorkspaces(monitorName: string, activeWorkspaceAddress: string): var {
        const rawList               = HyprlandService.workspaces.values ?? HyprlandService.workspaces ?? [];
        const seenAddresses         = {};
        const otherMonitorAddresses = {};
        const collected             = [];

        for (let i = 0; i < rawList.length; i++) {
            const workspace = rawList[i];
            const address   = HyprlandService.workspaceAddress(workspace);
            if (!address || address.startsWith("special:") || (workspace?.lastIpcObject?.type ?? "") === "special")
                continue;
            const workspaceMonitor = workspace.monitor?.name ?? workspace.lastIpcObject?.monitor ?? "";
            if (workspaceMonitor !== monitorName) {
                if (workspaceMonitor !== "")
                    otherMonitorAddresses[address] = true;
                continue;
            }
            seenAddresses[address] = true;
            collected.push({
                address: address,
                name: workspace.name ?? address
            });
        }

        if (activeWorkspaceAddress !== "" && !seenAddresses[activeWorkspaceAddress]) {
            seenAddresses[activeWorkspaceAddress] = true;
            collected.push({
                address: activeWorkspaceAddress,
                name: activeWorkspaceAddress
            });
        }

        if (Configs.overview.showEmptyWorkspaces) {
            let maxNumericWorkspace = 0;
            for (let i = 0; i < collected.length; i++) {
                const parsedNumber = root.parsePositiveWorkspaceNumber(collected[i].address);
                if (parsedNumber > maxNumericWorkspace)
                    maxNumericWorkspace = parsedNumber;
            }

            for (let workspaceNumber = 1; workspaceNumber <= maxNumericWorkspace; workspaceNumber++) {
                const address = String(workspaceNumber);
                if (seenAddresses[address] || otherMonitorAddresses[address])
                    continue;
                seenAddresses[address] = true;
                collected.push({
                    address: address,
                    name: address
                });
            }
        }

        collected.sort((first, second) => {
            const firstNumber  = root.parsePositiveWorkspaceNumber(first.address);
            const secondNumber = root.parsePositiveWorkspaceNumber(second.address);
            if (firstNumber > 0 && secondNumber > 0)
                return firstNumber - secondNumber;
            if (firstNumber > 0)
                return -1;
            if (secondNumber > 0)
                return 1;
            return first.address.localeCompare(second.address);
        });
        return collected;
    }

    function                moveFocusedWindowByStep(panelState: var, delta: int): bool {
        const list = panelState.workspaceToplevels;
        if (list.length === 0 || panelState.focusedWindowIndex < 0 || panelState.focusedWindowIndex >= list.length)
            return false;
        const focusedToplevel  = list[panelState.focusedWindowIndex];
        const currentCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.effectiveWorkspaceAddress, panelState.nextWorkspaceAddress);
        const maxCardIndex     = panelState.monitorWorkspaces.length;
        const targetCardIndex  = Math.max(0, Math.min(maxCardIndex, currentCardIndex + delta));
        if (targetCardIndex === currentCardIndex)
            return true;
        const targetAddress = root.workspaceAddressForCardIndex(panelState, targetCardIndex);
        if (targetAddress === "")
            return false;
        panelState.pendingFocusedWindowAddress = focusedToplevel?.address ?? "";
        panelState.selectedWorkspaceAddress    = targetAddress;
        panelState.focusedCardIndex            = targetCardIndex;
        root.moveToplevelToWorkspace(focusedToplevel, targetAddress);
        return true;
    }

    function                moveToplevelToWorkspace(toplevel: var, targetWorkspaceAddress: string): void {
        if (targetWorkspaceAddress === "" || !toplevel || targetWorkspaceAddress === HyprlandService.toplevelWorkspaceAddress(toplevel))
            return;
        const address = root.normalizedAddress(toplevel.address ?? "");
        if (address === "")
            return;
        HyprlandService.dispatch(`hl.dsp.window.move({ window = 'address:${address}', workspace = ${targetWorkspaceAddress}, follow = false })`);
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }

    function                nextWorkspaceAddress(activeWorkspaceAddress: string): string {
        const rawList = HyprlandService.workspaces.values ?? HyprlandService.workspaces ?? [];
        let maxNumber = root.parsePositiveWorkspaceNumber(activeWorkspaceAddress);
        for (let i = 0; i < rawList.length; i++) {
            const address = HyprlandService.workspaceAddress(rawList[i]);
            if (!address || address.startsWith("special:"))
                continue;
            const numericValue = root.parsePositiveWorkspaceNumber(address);
            if (numericValue > maxNumber)
                maxNumber = numericValue;
        }
        return String(maxNumber + 1);
    }

    function                normalizedAddress(address: string): string {
        if (!address)
            return "";
        return address.startsWith("0x") ? address : ("0x" + address);
    }

    function                parsePositiveWorkspaceNumber(address: string): int {
        if (!/^[1-9]\d*$/.test(address))
            return 0;
        return parseInt(address, 10);
    }

    function                requestMonitorFocus(monitorName: string): void {
        if (!monitorName || root.isSwitchingMonitor)
            return;
        root.isSwitchingMonitor = true;
        monitorSwitchCooldownTimer.restart();
        HyprlandService.dispatch(`hl.dsp.focus({ monitor = ${JSON.stringify(monitorName)} })`);
    }

    function                resetPanelToActiveWorkspace(panelState: var): void {
        const targetAddress                    = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
        panelState.hoveredWorkspaceAddress     = "";
        panelState.hoveredWindowAddress        = "";
        panelState.selectedWorkspaceAddress    = targetAddress;
        panelState.activeFocusZone             = "cards";
        panelState.focusedWindowIndex          = 0;
        panelState.draggedToplevel             = null;
        panelState.dragTargetWorkspaceAddress  = "";
        panelState.lockedToplevel              = null;
        panelState.pendingFocusedWindowAddress = "";
        panelState.focusedCardIndex            = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, targetAddress, panelState.nextWorkspaceAddress);
    }

    function                syncLockedToplevel(panelState: var): void {
        if (!panelState.lockedToplevel)
            return;
        const lockedAddress = panelState.lockedToplevel.address ?? "";
        if (root.findToplevelIndexByAddress(panelState.workspaceToplevels, lockedAddress) < 0)
            panelState.lockedToplevel = null;
    }

    function                syncPanelToActiveWorkspace(panelState: var): void {
        if (!Configs.overview.followActiveWorkspace || !panelState.isTargetMonitor || !root.isOpen)
            return;
        if (panelState.draggedToplevel !== null)
            return;
        const targetAddress = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
        if (panelState.lockedToplevel !== null) {
            panelState.hoveredWorkspaceAddress = "";
            panelState.hoveredWindowAddress    = "";
            panelState.focusedCardIndex        = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, targetAddress, panelState.nextWorkspaceAddress);
            return;
        }
        panelState.hoveredWorkspaceAddress     = "";
        panelState.hoveredWindowAddress        = "";
        panelState.pendingFocusedWindowAddress = "";
        panelState.selectedWorkspaceAddress    = targetAddress;
        panelState.focusedCardIndex            = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, targetAddress, panelState.nextWorkspaceAddress);
        if (panelState.activeFocusZone === "grid") {
            panelState.focusedWindowIndex = 0;
            if (panelState.workspaceToplevels.length === 0)
                panelState.activeFocusZone = "cards";
        }
    }

    function                syncSelectedWorkspaceToFocusedCard(panelState: var): void {
        const address = root.workspaceAddressForCardIndex(panelState, panelState.focusedCardIndex);
        if (address !== "")
            panelState.selectedWorkspaceAddress = address;
    }

    function                syncToplevelsBounds(panelState: var): void {
        root.syncLockedToplevel(panelState);
        const list  = panelState.workspaceToplevels;
        const count = list.length;
        if (panelState.pendingFocusedWindowAddress !== "") {
            const pendingIndex = root.findToplevelIndexByAddress(list, panelState.pendingFocusedWindowAddress);
            if (pendingIndex >= 0) {
                panelState.focusedWindowIndex          = pendingIndex;
                panelState.pendingFocusedWindowAddress = "";
                if (panelState.inputMode === "keyboard")
                    panelState.activeFocusZone = "grid";
                return;
            }
        }
        if (count === 0) {
            panelState.focusedWindowIndex = 0;
            if (panelState.activeFocusZone === "grid" && panelState.pendingFocusedWindowAddress === "") {
                panelState.activeFocusZone  = "cards";
                panelState.focusedCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.effectiveWorkspaceAddress, panelState.nextWorkspaceAddress);
            }
        } else if (panelState.focusedWindowIndex >= count) {
            panelState.focusedWindowIndex = count - 1;
        }
    }

    function                syncWorkspacesBounds(panelState: var): void {
        const list = panelState.monitorWorkspaces;
        if (panelState.focusedCardIndex > list.length)
            panelState.focusedCardIndex = list.length;
        if (panelState.hoveredWorkspaceAddress !== "" && panelState.hoveredWorkspaceAddress !== panelState.nextWorkspaceAddress && !root.hasWorkspaceAddress(list, panelState.hoveredWorkspaceAddress))
            panelState.hoveredWorkspaceAddress = "";
        if (panelState.selectedWorkspaceAddress !== panelState.nextWorkspaceAddress && !root.hasWorkspaceAddress(list, panelState.selectedWorkspaceAddress)) {
            panelState.selectedWorkspaceAddress = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
            panelState.focusedCardIndex         = root.findWorkspaceCardIndex(list, panelState.selectedWorkspaceAddress, panelState.nextWorkspaceAddress);
        } else if (panelState.lockedToplevel === null) {
            panelState.focusedCardIndex = root.findWorkspaceCardIndex(list, panelState.selectedWorkspaceAddress, panelState.nextWorkspaceAddress);
        }
    }

    function                toggleLockedToplevel(panelState: var, toplevel: var, cardIndex: int): void {
        if (!toplevel)
            return;
        const targetAddress = toplevel.address ?? "";
        if (panelState.lockedToplevel !== null && (panelState.lockedToplevel.address ?? "") === targetAddress)
            root.unlockToplevel(panelState, panelState.inputMode === "keyboard");
        else
            root.lockToplevel(panelState, toplevel, cardIndex);
    }

    function                unlockToplevel(panelState: var, returnToGrid: bool): void {
        const lockedAddress       = panelState.lockedToplevel?.address ?? "";
        panelState.lockedToplevel = null;
        if (Configs.overview.followActiveWorkspace) {
            const activeAddress                 = panelState.monitorActiveWorkspaceAddress !== "" ? panelState.monitorActiveWorkspaceAddress : "1";
            panelState.selectedWorkspaceAddress = activeAddress;
        }
        panelState.focusedCardIndex = root.findWorkspaceCardIndex(panelState.monitorWorkspaces, panelState.selectedWorkspaceAddress, panelState.nextWorkspaceAddress);
        if (returnToGrid && panelState.workspaceToplevels.length > 0) {
            const existingIndex = root.findToplevelIndexByAddress(panelState.workspaceToplevels, lockedAddress);
            if (existingIndex >= 0)
                panelState.focusedWindowIndex = existingIndex;
            else
                panelState.focusedWindowIndex = Math.min(panelState.focusedWindowIndex, panelState.workspaceToplevels.length - 1);
            panelState.activeFocusZone = "grid";
        }
    }

    function                updatePointerInputMode(panelState: var, currentPoint: point): void {
        if (panelState.lastPointerPosition.x < 0) {
            panelState.lastPointerPosition = currentPoint;
            return;
        }
        const movedDistance = Math.hypot(currentPoint.x - panelState.lastPointerPosition.x, currentPoint.y - panelState.lastPointerPosition.y);
        if (movedDistance > 3) {
            panelState.lastPointerPosition = currentPoint;
            panelState.inputMode           = "mouse";
        }
    }

    function                workspaceAddressAtScenePoint(repeater: var, trailingCard: var, nextAddress: string, sceneX: real, sceneY: real): string {
        if (repeater) {
            for (let i = 0; i < repeater.count; i++) {
                const card = repeater.itemAt(i);
                if (!card)
                    continue;
                const localPoint = card.mapFromItem(null, sceneX, sceneY);
                if (card.contains(localPoint))
                    return card.workspaceAddress ?? "";
            }
        }
        if (trailingCard) {
            const newLocalPoint = trailingCard.mapFromItem(null, sceneX, sceneY);
            if (trailingCard.contains(newLocalPoint))
                return nextAddress;
        }
        return "";
    }

    function                workspaceAddressForCardIndex(panelState: var, cardIndex: int): string {
        const list = panelState.monitorWorkspaces;
        if (cardIndex >= 0 && cardIndex < list.length)
            return list[cardIndex].address;
        if (cardIndex === list.length)
            return panelState.nextWorkspaceAddress;
        return "";
    }

    function                workspaceCardBorderColor(isDragOver: bool, isKeyboardFocused: bool, isSelected: bool, isHovered: bool): color {
        if (isDragOver)
            return ColorsService.m3Colors.m3Tertiary;
        if (isKeyboardFocused)
            return ColorsService.m3Colors.m3Primary;
        if (isSelected)
            return ColorsService.m3Colors.m3Secondary;
        if (isHovered)
            return ColorsService.m3Colors.m3Outline;
        return ColorsService.m3Colors.m3OutlineVariant;
    }

    function                workspaceLabel(workspaceAddress: string, workspaceName: string, isNewWorkspaceCard: bool): string {
        if (isNewWorkspaceCard)
            return qsTr("New Workspace");
        if (workspaceName !== "" && workspaceName !== workspaceAddress)
            return workspaceName;
        return qsTr("Workspace %1").arg(workspaceAddress);
    }

    function                workspaceLabelForCardIndex(panelState: var, cardIndex: int): string {
        const list = panelState.monitorWorkspaces;
        if (cardIndex >= 0 && cardIndex < list.length)
            return root.workspaceLabel(list[cardIndex].address, list[cardIndex].name, false);
        if (cardIndex === list.length)
            return root.workspaceLabel(panelState.nextWorkspaceAddress, "", true);
        return "";
    }

    Timer {
        id: closeSurfaceTimer

        interval: Appearance.animations.durations.normal
        repeat: false
        onTriggered: {
            if (!root.isOpen) {
                root.surfaceMapped = false;
                GlobalStates.requestGc();
            }
        }
    }

    Timer {
        id: monitorSwitchCooldownTimer

        interval: 100
        repeat: false
        onTriggered: root.isSwitchingMonitor = false
    }

    Connections {

        function onIsOverviewOpenChanged(): void {
            if (GlobalStates.isOverviewOpen) {
                if (!root.isFeatureEnabled) {
                    GlobalStates.closePanel("overview");
                    return;
                }
                closeSurfaceTimer.stop();
                root.openedMonitorName = HyprlandService.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
                Hyprland.refreshMonitors();
                Hyprland.refreshWorkspaces();
                Hyprland.refreshToplevels();
                root.surfaceMapped = true;
            } else {
                closeSurfaceTimer.restart();
            }
        }

        target: GlobalStates
    }

    Connections {

        function onEnabledChanged(): void {
            if (!Configs.overview.enabled && GlobalStates.isOverviewOpen)
                GlobalStates.closePanel("overview");
        }

        target: Configs.overview
    }

    Connections {

        function onScreensChanged(): void {
            if (!root.surfaceMapped || Configs.generals.followFocusMonitor)
                return;
            const screens = Quickshell.screens;
            for (let i = 0; i < screens.length; i++) {
                if (screens[i].name === root.openedMonitorName)
                    return;
            }
            root.openedMonitorName = HyprlandService.focusedMonitor?.name ?? screens[0]?.name ?? "";
        }

        target: Quickshell
    }
}
