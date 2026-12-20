pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Feedback
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

import "../Components"

ColumnLayout {
    id: root

    readonly property real maxCoreFrequencyMHz: {
        let peak    = 3000;
        const cores = SystemUsageService.cpuCores ?? [];
        for (let index = 0; index < cores.length; index++) {
            if (cores[index].freqMHz > peak)
                peak = cores[index].freqMHz;
        }
        return peak;
    }

    Layout.fillWidth: true
    spacing: Appearance.spacing.large

    MonitorCard {
        title: qsTr("CPU & Thermals")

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
                    text: qsTr("%1 logical cores").arg((SystemUsageService.cpuCores ?? []).length)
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

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.normal
            columns: 3
            rowSpacing: Appearance.spacing.normal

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
        readonly property int  usedPercent: SystemUsageService.memTotal > 0 ? Math.round((SystemUsageService.memUsed / SystemUsageService.memTotal) * 100) : 0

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
                value: memoryCard.usedPercent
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
