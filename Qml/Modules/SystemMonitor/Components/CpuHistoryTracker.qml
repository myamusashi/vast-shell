pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Services.SystemMonitor

Scope {
    id: root

    readonly property int maxPoints: SystemMonitorMetrics.cpuHistoryMaxPoints
    readonly property var overallSamples: SystemMonitorMetrics.cpuOverallSamples
    readonly property int revision: SystemMonitorMetrics.cpuHistoryRevision

    function              refreshNow(): void {
        SystemMonitorMetrics.refreshCpuHistoryNow();
    }

    function              samplesForCore(coreId: int): var {
        return SystemMonitorMetrics.samplesForCore(coreId);
    }
}
