pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs

Scope {
    id: root

    // `toplevels` arrives already ordered with that workspace's last focused
    // window first.
    required property var       toplevels

    readonly property real      boardHeight: Math.min(root.maxBoardHeight, Math.ceil(root.shownRows * root.cellSize + Math.max(0, root.shownRows - 1) * root.cellGap + root.cardPadding * 2))
    readonly property real      boardWidth: Math.min(Math.max(160, Math.floor(root.maxAvailableWidth)), Math.ceil(root.shownColumns * root.cellSize + Math.max(0, root.shownColumns - 1) * root.cellGap + root.cardPadding * 2))
    readonly property real      cardPadding: Appearance.padding.small
    readonly property real      cellGap: Appearance.margin.small
    readonly property int       cells: 9
    readonly property real      cellSize: {
        const maxGridH = Math.max(160, Math.floor(root.maxAvailableHeight) - root.cardPadding * 2 - 2 * root.cellGap);
        return Math.max(96, Math.min(150, Math.floor(maxGridH / 3)));
    }
    readonly property int       columns: 3
    readonly property real      maxBoardHeight: Math.ceil(3 * root.cellSize + 2 * root.cellGap + root.cardPadding * 2)
    readonly property list<var> orderedToplevels: {
        const live = [...(root.toplevels ?? [])].slice(0, root.cells);
        if (root.latchedOrder.length === 0)
            return live;

        const byAddress = {};
        for (const toplevel of live)
            byAddress[toplevel.address] = toplevel;

        return root.latchedOrder.map(address => byAddress[address]).filter(toplevel => toplevel !== undefined);
    }
    readonly property int       shownColumns: Math.min(root.columns, root.shownCount)
    readonly property int       shownCount: root.orderedToplevels.length
    readonly property int       shownRows: Math.ceil(root.shownCount / root.columns)

    // Cell currently under the pointer, -1 when it is off the grid
    property int                hoveredIndex: -1
    // Cell order as it stood when the board opened; empty while it is closed.
    property var                latchedOrder: []
    property real               maxAvailableHeight: 480
    property real               maxAvailableWidth: 500

    function                    activateCell(index: int): bool {
        if (index < 0)
            return false;
        const target = root.orderedToplevels[index];
        if (!target)
            return false;
        target.wayland?.activate();
        return true;
    }

    // Cell under a board-relative point, or -1 outside the grid.
    function                    cellAt(x: real, y: real): int {
        const column = Math.floor((x - root.cardPadding) / (root.cellSize + root.cellGap));
        const row    = Math.floor((y - root.cardPadding) / (root.cellSize + root.cellGap));
        if (column < 0 || column >= root.shownColumns || row < 0 || row >= root.shownRows)
            return -1;
        const index = row * root.columns + column;
        return index < root.shownCount ? index : -1;
    }

    // Freeze the hovered workspace's window list, so the board keeps showing it
    // after the pointer has left the dot.
    function                    latch(): void {
        const latched = root.latchOrder(root.toplevels);
        if (latched.length > 0 && latched.join() !== root.latchedOrder.join())
            root.latchedOrder = latched;
    }

    // Snapshot the display order at open time, so it outlives the activation
    // the click is about to cause.
    function                    latchOrder(list: var): var {
        return [...(list ?? [])].slice(0, root.cells).map(toplevel => toplevel.address);
    }

    function                    reset(): void {
        root.hoveredIndex = -1;
        root.latchedOrder = [];
    }

    onToplevelsChanged: root.latch()
}
