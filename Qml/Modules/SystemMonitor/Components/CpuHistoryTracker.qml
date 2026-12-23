pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.States
import qs.Services

Scope {
    id: root

    readonly property int maxPoints: 30

    property var          coreSamplesById: ({})
    property var          overallSamples: []
    property int          revision: 0
    property bool         seededReadySample: false

    function              appendPoint(existingSamples: var, value: real): var {
        const next = existingSamples && existingSamples.length >= 2 ? existingSamples.slice() : [value, value];
        next.push(value);
        if (next.length > root.maxPoints)
            next.shift();
        return next;
    }

    function              clampNormalized(percent: real): real {
        return Math.max(0, Math.min(1, percent / 100.0));
    }

    function              ensureCoresInitialized(): void {
        const cores = SystemUsageService.cpuCores;
        const count = cores?.count ?? 0;
        if (count === 0)
            return;

        let changed   = false;
        const nextMap = Object.assign({}, root.coreSamplesById);
        for (let index = 0; index < count; index++) {
            const entry  = cores.get(index);
            const coreId = entry?.coreId ?? index;
            if (nextMap[coreId] === undefined) {
                const normalized = root.clampNormalized(entry?.usagePercent ?? 0);
                nextMap[coreId]  = [normalized, normalized];
                changed          = true;
            }
        }
        if (changed) {
            root.coreSamplesById = nextMap;
            root.revision++;
        }
    }

    function              recordSample(replacePlaceholder: bool): void {
        const overallValue = root.clampNormalized(SystemUsageService.cpuPerc);
        const nextOverall  = replacePlaceholder ? [overallValue, overallValue] : root.appendPoint(root.overallSamples, overallValue);

        const cores        = SystemUsageService.cpuCores;
        const count        = cores?.count ?? 0;
        const nextMap      = {};
        for (let index = 0; index < count; index++) {
            const entry      = cores.get(index);
            const coreId     = entry?.coreId ?? index;
            const normalized = root.clampNormalized(entry?.usagePercent ?? 0);
            nextMap[coreId]  = replacePlaceholder ? [normalized, normalized] : root.appendPoint(root.coreSamplesById[coreId], normalized);
        }

        root.overallSamples  = nextOverall;
        root.coreSamplesById = nextMap;
        root.revision++;
    }

    function              refreshNow(): void {
        root.recordSample(false);
        if (sampleTimer.running)
            sampleTimer.restart();
    }

    function              samplesForCore(coreId: int): var {
        void root.revision;
        return root.coreSamplesById[coreId] ?? [0, 0];
    }

    Component.onCompleted: {
        root.seededReadySample = SystemUsageService.cpuUsageReady;
        root.recordSample(true);
    }

    Timer {
        id: sampleTimer

        interval: 2000
        repeat: true
        running: GlobalStates.isSystemMonitorOpen
        onTriggered: root.recordSample(false)
    }

    Connections {

        function onCpuUsageReadyChanged(): void {
            if (!SystemUsageService.cpuUsageReady)
                return;
            const replace          = !root.seededReadySample && root.overallSamples.length <= 2;
            root.seededReadySample = true;
            root.recordSample(replace);
            if (sampleTimer.running)
                sampleTimer.restart();
        }

        target: SystemUsageService
    }

    Connections {

        function onModelReset(): void {
            root.ensureCoresInitialized();
        }

        target: SystemUsageService.cpuCores
    }
}
