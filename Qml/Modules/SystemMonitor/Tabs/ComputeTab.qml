pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Feedback
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.SystemMonitor
import qs.Services.Theme

import "../Components"

ColumnLayout {
    id: root

    readonly property int  coreCount: SystemUsageService.cpuCores?.count ?? 0
    readonly property var  graphModes: [
        {
            icon: "show_chart",
            label: qsTr("Overall")
        },
        {
            icon: "grid_view",
            label: qsTr("Logical processors")
        }
    ]
    readonly property int  logicalGraphColumns: {
        if (root.coreCount <= 1)
            return 1;
        if (root.coreCount <= 4)
            return 2;
        if (root.coreCount <= 6)
            return 3;
        if (root.coreCount <= 16)
            return 4;
        if (root.coreCount <= 20)
            return 5;
        if (root.coreCount <= 24)
            return 6;
        return 8;
    }
    readonly property int  logicalGraphHeight: {
        if (root.coreCount <= 1)
            return 170;
        if (root.coreCount <= 2)
            return 132;
        if (root.coreCount <= 4)
            return 116;
        if (root.coreCount <= 8)
            return 102;
        if (root.coreCount <= 16)
            return 88;
        return 80;
    }
    readonly property real maxCoreFrequencyMHz: Math.max(3000, root.peakReportedFrequencyMHz)
    readonly property int  peakReportedFrequencyMHz: {
        void root.coreFrequencyRevision;
        let peak    = 0;
        const cores = SystemUsageService.cpuCores;
        const count = cores?.count ?? 0;
        for (let index = 0; index < count; index++) {
            const frequency = cores.get(index)?.freqMHz ?? 0;
            if (frequency > peak)
                peak = frequency;
        }
        return peak;
    }
    readonly property bool showLogicalProcessors: root.graphMode === 1

    property int           coreFrequencyRevision: 0
    property int           graphMode: 0
    property int           refreshTrigger: 0

    signal                 graphModeSelected(int mode)

    Layout.fillWidth: true
    spacing: Appearance.spacing.large
    onRefreshTriggerChanged: historyTracker.refreshNow()

    CpuHistoryTracker {
        id: historyTracker
    }

    Connections {

        function onDataChanged(): void {
            root.coreFrequencyRevision++;
        }

        function onModelReset(): void {
            root.coreFrequencyRevision++;
        }

        target: SystemUsageService.cpuCores
    }

    MonitorCard {
        title: qsTr("CPU & Thermals")
        headerTrailing: ConnectedButtonGroup {
            compact: true
            currentIndex: root.graphMode
            model: root.graphModes
            onClicked: index => root.graphModeSelected(index)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: SystemUsageService.cpuName || qsTr("Processor")
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("%1 logical cores").arg(root.coreCount)
                }
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Green
                label: qsTr("Load")
                valueText: SystemUsageService.cpuPerc + "%"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Primary
                label: qsTr("CPU Temp")
                valueText: SystemUsageService.cpuTemp + "°C"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Tertiary
                label: qsTr("GPU Temp")
                valueText: SystemUsageService.gpuTemp + "°C"
            }
        }

        CpuUsageGraph {
            Layout.fillWidth: true
            Layout.preferredHeight: 170
            samples: historyTracker.overallSamples
            visible: !root.showLogicalProcessors

            ColumnLayout {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: Appearance.margin.small
                anchors.top: parent.top
                z: 1

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "100%"
                }

                Item {
                    Layout.fillHeight: true
                }

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "50%"
                }

                Item {
                    Layout.fillHeight: true
                }

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "0%"
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: root.showLogicalProcessors

            GridLayout {
                Layout.fillWidth: true
                columnSpacing: Appearance.spacing.small
                columns: root.logicalGraphColumns
                rowSpacing: Appearance.spacing.small

                Repeater {
                    model: SystemUsageService.cpuCores
                    delegate: LogicalProcessorGraph {
                        id: logicalCoreDelegate

                        required property int freqMHz

                        Layout.fillWidth: true
                        Layout.preferredHeight: root.logicalGraphHeight
                        frequencyMegahertz: logicalCoreDelegate.freqMHz
                        samples: {
                            void historyTracker.revision;
                            return historyTracker.samplesForCore(logicalCoreDelegate.coreId);
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("60 seconds")
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: root.peakReportedFrequencyMHz > 0 ? qsTr("100% scale · Peak %1 MHz").arg(root.peakReportedFrequencyMHz) : qsTr("100% scale")
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.normal
            columns: 3
            rowSpacing: Appearance.spacing.normal
            visible: !root.showLogicalProcessors

            Repeater {
                model: SystemUsageService.cpuCores
                delegate: Rectangle {
                    id: coreDelegate

                    required property int freqMHz
                    required property int index

                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3SurfaceContainer
                    implicitHeight: coreColumn.implicitHeight + Appearance.margin.normal * 2
                    radius: Appearance.rounding.normal

                    ColumnLayout {
                        id: coreColumn

                        anchors.fill: parent
                        anchors.margins: Appearance.margin.normal
                        spacing: Appearance.spacing.small

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Core %1").arg(coreDelegate.index)
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.family: Fonts.mono
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: `${coreDelegate.freqMHz} MHz`
                            }
                        }

                        UsageBar {
                            Layout.fillWidth: true
                            barHeight: 6
                            fillColor: ColorsService.m3Colors.m3Green
                            ratio: root.maxCoreFrequencyMHz > 0 ? coreDelegate.freqMHz / root.maxCoreFrequencyMHz : 0
                        }
                    }
                }
            }
        }
    }

    MonitorCard {
        id: memoryCard

        readonly property real freeGiB: Math.max(0, totalGiB - usedGiB)
        readonly property real totalGiB: SystemUsageService.memTotal / 1048576
        readonly property real usedGiB: SystemUsageService.memUsed / 1048576

        title: qsTr("Memory (RAM)")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.large

            CircularGauge {
                circleColor: ColorsService.m3Colors.m3Green
                implicitHeight: 96
                implicitWidth: 96
                text: value + "%"
                textSize: Appearance.fonts.size.medium
                value: SystemMonitorMetrics.memoryPercent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("RAM Size")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3Green
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: memoryCard.totalGiB.toFixed(2) + " GiB"
                    }
                }

                UsageBar {
                    Layout.fillWidth: true
                    barHeight: 14
                    fillColor: ColorsService.m3Colors.m3Green
                    ratio: SystemUsageService.memTotal > 0 ? SystemUsageService.memUsed / SystemUsageService.memTotal : 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.large

                    LegendValue {
                        label: qsTr("Used")
                        swatchColor: ColorsService.m3Colors.m3Green
                        valueText: memoryCard.usedGiB.toFixed(2) + " GiB"
                    }

                    LegendValue {
                        label: qsTr("Free")
                        swatchColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.25)
                        valueText: memoryCard.freeGiB.toFixed(2) + " GiB"
                    }
                }
            }
        }
    }
}
