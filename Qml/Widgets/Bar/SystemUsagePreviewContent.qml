pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.SystemMonitor
import qs.Services.Theme

Item {
    id: root

    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.padding.normal
        spacing: Appearance.spacing.small

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.weight: Font.DemiBold
            text: qsTr("CPU · %1").arg(SystemMonitorMetrics.cpuUsageText)
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            text: SystemUsageService.cpuName || qsTr("Processor")
            wrapMode: Text.Wrap
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.weight: Font.DemiBold
            text: qsTr("Memory · %1").arg(SystemMonitorMetrics.memoryUsageText)
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            text: SystemUsageService.memTotal > 0 ? qsTr("%1 used / %2 total\n%3 available").arg(SystemUsageService.formatKiB(SystemUsageService.memUsed)).arg(SystemUsageService.formatKiB(SystemUsageService.memTotal)).arg(SystemUsageService.formatKiB(Math.max(0, SystemUsageService.memTotal - SystemUsageService.memUsed))) : qsTr("Memory usage unavailable")
            wrapMode: Text.Wrap
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
