pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Vast.SystemUsage

import qs.Services.Theme

Singleton {
    id: root

    readonly property int  actionsWidth: 68
    readonly property int  commandMinimumWidth: 100
    readonly property int  cpuWidth: 74
    readonly property int  headerButtonHorizontalPadding: 5
    readonly property int  headerButtonVerticalPadding: 4
    readonly property int  headerHeight: 40
    readonly property real highMemoryThresholdBytes: 1073741824
    readonly property int  identifierWidth: 68
    readonly property int  memoryWidth: 92
    readonly property int  rowHeight: 46
    readonly property var  searchScopes: [
        {
            label: qsTr("All"),
            scope: ProcessModel.ScopeAll
        },
        {
            label: qsTr("Program"),
            scope: ProcessModel.ScopeProgram
        },
        {
            label: qsTr("User"),
            scope: ProcessModel.ScopeUser
        },
        {
            label: qsTr("PID"),
            scope: ProcessModel.ScopePid
        }
    ]
    readonly property var  tableColumns: [
        {
            alignRight: true,
            column: ProcessModel.SortByPid,
            fill: false,
            label: qsTr("PID"),
            width: root.identifierWidth
        },
        {
            alignRight: false,
            column: ProcessModel.SortByProgram,
            fill: true,
            label: qsTr("Command"),
            width: 0
        },
        {
            alignRight: false,
            column: ProcessModel.SortByUser,
            fill: false,
            label: qsTr("User"),
            width: root.userWidth
        },
        {
            alignRight: true,
            column: ProcessModel.SortByMemory,
            fill: false,
            label: qsTr("Mem"),
            width: root.memoryWidth
        },
        {
            alignRight: true,
            column: ProcessModel.SortByCpu,
            fill: false,
            label: qsTr("CPU%"),
            width: root.cpuWidth
        },
        {
            alignRight: true,
            column: ProcessModel.SortByTimePlus,
            fill: false,
            label: qsTr("Time+"),
            width: root.timeWidth
        }
    ]
    readonly property int  timeWidth: 90
    readonly property int  userWidth: 96

    function               actionFeedbackText(processIdentifier: int, action: string, processName: string, success: bool, errorMessage: string): string {
        if (success) {
            const signalLabel = action === "kill" ? "SIGKILL" : "SIGTERM";
            return qsTr("Sent %1 to %2 (PID %3).").arg(signalLabel).arg(processName || qsTr("process")).arg(processIdentifier);
        }
        return qsTr("Could not %1 PID %2: %3").arg(action === "kill" ? qsTr("kill") : qsTr("terminate")).arg(processIdentifier).arg(errorMessage);
    }

    function               confirmationBody(processName: string, processIdentifier: int, processUser: string, processCommand: string, forceKill: bool): string {
        if (forceKill)
            return qsTr("Force kill \"%1\" (PID %2, user %3) with SIGKILL?\n\nThis stops the process immediately and unsaved data may be lost.\n\nCommand: %4").arg(processName).arg(processIdentifier).arg(processUser).arg(processCommand);
        return qsTr("Send SIGTERM to stop \"%1\" (PID %2, user %3)?\n\nCommand: %4").arg(processName).arg(processIdentifier).arg(processUser).arg(processCommand);
    }

    function               confirmationConfirmText(forceKill: bool): string {
        return forceKill ? qsTr("Force Kill") : qsTr("Terminate");
    }

    function               confirmationTitle(forceKill: bool): string {
        return forceKill ? qsTr("Force Kill Process") : qsTr("Terminate Process");
    }

    function               cpuAccentColor(cpuPercent: real): color {
        if (cpuPercent >= 50)
            return ColorsService.m3Colors.m3Error;
        if (cpuPercent >= 15)
            return ColorsService.m3Colors.m3Tertiary;
        if (cpuPercent >= 0.5)
            return ColorsService.m3Colors.m3Green;
        return ColorsService.m3Colors.m3OnSurfaceVariant;
    }

    function               memoryAccentColor(memoryBytes: real): color {
        return memoryBytes >= root.highMemoryThresholdBytes ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface;
    }

    function               scopeIndex(scopeValue: int): int {
        for (let index = 0; index < root.searchScopes.length; index++) {
            if (root.searchScopes[index].scope === scopeValue)
                return index;
        }
        return 0;
    }

    function               searchPlaceholder(scopeValue: int): string {
        switch (scopeValue) {
        case ProcessModel.ScopeProgram:
            return qsTr("Search by program name or command...");
        case ProcessModel.ScopeUser:
            return qsTr("Search by username...");
        case ProcessModel.ScopePid:
            return qsTr("Search by PID...");
        default:
            return qsTr("Search by program, user, or PID...");
        }
    }
}
