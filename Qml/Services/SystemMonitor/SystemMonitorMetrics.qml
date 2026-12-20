pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.Services

Singleton {
    id: root

    readonly property int    appsTabIndex: 5
    readonly property string cpuUsageText: SystemUsageService.cpuUsageReady ? qsTr("%1%").arg(SystemUsageService.cpuPerc) : "—"
    readonly property string headerSubtitle: {
        const parts = [qsTr("CPU %1%").arg(SystemUsageService.cpuPerc), qsTr("RAM %1%").arg(root.memoryPercent)];
        if (SystemUsageService.uptimeFormatted !== "")
            parts.push(qsTr("Up %1").arg(SystemUsageService.uptimeFormatted));
        return parts.join(" · ");
    }
    readonly property int    memoryPercent: SystemUsageService.memTotal > 0 ? Math.round((SystemUsageService.memUsed / SystemUsageService.memTotal) * 100) : 0
    readonly property string memoryUsageText: SystemUsageService.memTotal > 0 ? qsTr("%1%").arg(root.memoryPercent) : "—"
    readonly property var    navigationSections: [
        {
            label: qsTr("Resources"),
            items: [
                {
                    icon: "memory",
                    label: qsTr("Compute")
                },
                {
                    icon: "storage",
                    label: qsTr("Storage")
                },
                {
                    icon: "lan",
                    label: qsTr("Network")
                },
                {
                    icon: "battery_full",
                    label: qsTr("Battery")
                },
                {
                    icon: "monitor",
                    label: qsTr("Graphics")
                }
            ]
        },
        {
            label: qsTr("Activity"),
            items: [
                {
                    icon: "apps",
                    label: qsTr("Apps")
                }
            ]
        }
    ]

    function                 formatPercent(part: real, total: real): string {
        if (total <= 0)
            return "0%";
        return Math.round((part / total) * 100) + "%";
    }
}
