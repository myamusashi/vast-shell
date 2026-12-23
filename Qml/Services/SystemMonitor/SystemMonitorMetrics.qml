pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.Services

Singleton {
    id: root

    readonly property int    appsTabIndex: 5
    readonly property bool   cpuHistoryActive: SystemUsageService.detailedRunning
    readonly property int    cpuHistoryMaxPoints: 30
    readonly property int    cpuHistoryStaleMilliseconds: 60000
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

    property var             cpuCoreSamplesById: ({})
    property int             cpuHistoryRevision: 0
    property bool            cpuHistorySeededReadySample: false
    property var             cpuOverallSamples: []
    property real            lastCpuHistorySampleMilliseconds: 0

    function                 appendHistoryPoint(existingSamples: var, value: real): var {
        const next = existingSamples && existingSamples.length >= 2 ? existingSamples.slice() : [value, value];
        next.push(value);
        if (next.length > root.cpuHistoryMaxPoints)
            next.shift();
        return next;
    }

    function                 clampNormalizedPercent(percent: real): real {
        return Math.max(0, Math.min(1, percent / 100.0));
    }

    function                 ensureCpuCoresInitialized(): void {
        const cores = SystemUsageService.cpuCores;
        const count = cores?.count ?? 0;
        if (count === 0)
            return;

        let changed   = false;
        const nextMap = Object.assign({}, root.cpuCoreSamplesById);
        for (let index = 0; index < count; index++) {
            const entry  = cores.get(index);
            const coreId = entry?.coreId ?? index;
            if (nextMap[coreId] === undefined) {
                const normalized = root.clampNormalizedPercent(entry?.usagePercent ?? 0);
                nextMap[coreId]  = [normalized, normalized];
                changed          = true;
            }
        }
        if (changed) {
            root.cpuCoreSamplesById = nextMap;
            root.cpuHistoryRevision++;
        }
    }

    function                 formatPercent(part: real, total: real): string {
        if (total <= 0)
            return "0%";
        return Math.round((part / total) * 100) + "%";
    }

    function                 recordCpuSample(replacePlaceholder: bool): void {
        const overallValue = root.clampNormalizedPercent(SystemUsageService.cpuPerc);
        const nextOverall  = replacePlaceholder ? [overallValue, overallValue] : root.appendHistoryPoint(root.cpuOverallSamples, overallValue);

        const cores        = SystemUsageService.cpuCores;
        const count        = cores?.count ?? 0;
        const nextMap      = {};
        for (let index = 0; index < count; index++) {
            const entry      = cores.get(index);
            const coreId     = entry?.coreId ?? index;
            const normalized = root.clampNormalizedPercent(entry?.usagePercent ?? 0);
            nextMap[coreId]  = replacePlaceholder ? [normalized, normalized] : root.appendHistoryPoint(root.cpuCoreSamplesById[coreId], normalized);
        }

        root.cpuOverallSamples                = nextOverall;
        root.cpuCoreSamplesById               = nextMap;
        root.lastCpuHistorySampleMilliseconds = Date.now();
        root.cpuHistoryRevision++;
    }

    function                 refreshCpuHistoryNow(): void {
        root.recordCpuSample(false);
        if (cpuHistoryTimer.running)
            cpuHistoryTimer.restart();
    }

    function                 samplesForCore(coreId: int): var {
        void root.cpuHistoryRevision;
        return root.cpuCoreSamplesById[coreId] ?? [0, 0];
    }

    Component.onCompleted: {
        root.cpuHistorySeededReadySample = SystemUsageService.cpuUsageReady;
        if (root.cpuHistoryActive)
            root.recordCpuSample(true);
    }
    onCpuHistoryActiveChanged: {
        if (!root.cpuHistoryActive)
            return;
        const stale = root.lastCpuHistorySampleMilliseconds <= 0 || (Date.now() - root.lastCpuHistorySampleMilliseconds) > root.cpuHistoryStaleMilliseconds;
        root.recordCpuSample(stale);
        cpuHistoryTimer.restart();
    }

    Timer {
        id: cpuHistoryTimer

        interval: 2000
        repeat: true
        running: root.cpuHistoryActive
        onTriggered: root.recordCpuSample(false)
    }

    Connections {

        function onCpuUsageReadyChanged(): void {
            if (!SystemUsageService.cpuUsageReady || !root.cpuHistoryActive)
                return;
            const replace                    = !root.cpuHistorySeededReadySample && root.cpuOverallSamples.length <= 2;
            root.cpuHistorySeededReadySample = true;
            root.recordCpuSample(replace);
            if (cpuHistoryTimer.running)
                cpuHistoryTimer.restart();
        }

        target: SystemUsageService
    }

    Connections {

        function onModelReset(): void {
            root.ensureCpuCoresInitialized();
        }

        target: SystemUsageService.cpuCores
    }
}
