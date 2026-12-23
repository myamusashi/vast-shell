pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Feedback
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.SystemMonitor.Components
import qs.Services
import qs.Services.Bar
import qs.Services.SystemMonitor
import qs.Services.Theme

Item {
    id: root

    readonly property int  coreCount: SystemUsageService.cpuCores?.count ?? 0
    readonly property real memoryAvailableKilobytes: Math.max(0, SystemUsageService.memTotal - SystemUsageService.memUsed)
    readonly property bool needsCoreGridScroll: BarPanelSizing.systemUsagePreviewTotalRows > BarPanelSizing.systemUsagePreviewVisibleRows

    property bool          active: true
    property bool          detailedSamplingRequested: false

    function               updateDetailedSampling(requested: bool): void {
        if (root.detailedSamplingRequested === requested)
            return;
        root.detailedSamplingRequested = requested;
        SystemUsageService.detailedConsumerCount += requested ? 1 : -1;
    }

    clip: true
    Component.onCompleted: root.updateDetailedSampling(root.active)
    Component.onDestruction: root.updateDetailedSampling(false)
    onActiveChanged: root.updateDetailedSampling(root.active)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.padding.normal
        spacing: Appearance.spacing.smaller

        Rectangle {
            Layout.fillHeight: true
            Layout.fillWidth: true
            border.color: ColorsService.m3Colors.m3OutlineVariant
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainerLow
            radius: Appearance.rounding.normal

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Appearance.padding.normal
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacing.small

                            Icon {
                                color: ColorsService.m3Colors.m3Green
                                font.pixelSize: Appearance.fonts.size.large
                                themedIcon: IconMap.speed
                                type: Icon.Material
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: qsTr("CPU")
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("· %1 logical").arg(root.coreCount)
                                visible: root.coreCount > 0
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            text: SystemUsageService.cpuName || qsTr("Processor")
                        }
                    }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        StyledText {
                            Layout.alignment: Qt.AlignRight
                            color: ColorsService.m3Colors.m3Green
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.large
                            font.weight: Font.DemiBold
                            text: SystemMonitorMetrics.cpuUsageText
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignRight
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.family: Fonts.mono
                            font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                            text: qsTr("%1°C").arg(Math.round(SystemUsageService.cpuTemp))
                            visible: SystemUsageService.cpuTemp > 0
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: BarPanelSizing.systemUsagePreviewGridHeight

                    ScrollView {
                        id: coreScrollView

                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ScrollBar.vertical.policy: (root.needsCoreGridScroll || coreScrollView.contentHeight > coreScrollView.height) ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                        anchors.fill: parent
                        clip: true
                        contentWidth: availableWidth
                        visible: root.coreCount > 0

                        GridLayout {
                            columnSpacing: BarPanelSizing.systemUsagePreviewGridGap
                            columns: BarPanelSizing.systemUsagePreviewColumns
                            rowSpacing: BarPanelSizing.systemUsagePreviewGridGap
                            width: coreScrollView.availableWidth

                            Repeater {
                                model: SystemUsageService.cpuCores
                                delegate: LogicalProcessorGraph {
                                    id: logicalCoreDelegate

                                    required property int freqMHz

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: BarPanelSizing.systemUsagePreviewRowHeight
                                    active: root.active
                                    compact: true
                                    frequencyMegahertz: logicalCoreDelegate.freqMHz
                                    samples: {
                                        void SystemMonitorMetrics.cpuHistoryRevision;
                                        return SystemMonitorMetrics.samplesForCore(logicalCoreDelegate.coreId);
                                    }
                                }
                            }
                        }
                    }

                    CpuUsageGraph {
                        active: root.active
                        anchors.fill: parent
                        gridLines: 3
                        samples: SystemMonitorMetrics.cpuOverallSamples
                        visible: root.coreCount === 0
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            border.color: ColorsService.m3Colors.m3OutlineVariant
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainerLow
            implicitHeight: memoryRow.implicitHeight + Appearance.padding.normal * 2
            radius: Appearance.rounding.normal

            RowLayout {
                id: memoryRow

                anchors.fill: parent
                anchors.margins: Appearance.padding.normal
                spacing: Appearance.spacing.normal

                CircularGauge {
                    Layout.alignment: Qt.AlignVCenter
                    circleColor: ColorsService.m3Colors.m3Primary
                    implicitHeight: 78
                    implicitWidth: 78
                    strokeWidth: 7
                    text: SystemMonitorMetrics.memoryUsageText
                    textPadding: 14
                    textSize: Appearance.fonts.size.normal
                    value: SystemMonitorMetrics.memoryPercent
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        Icon {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.large
                            themedIcon: IconMap.memory
                            type: Icon.Material
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: qsTr("Memory")
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.Medium
                            text: SystemUsageService.memTotal > 0 ? SystemUsageService.formatKiB(SystemUsageService.memTotal) : "—"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small
                        visible: SystemUsageService.memTotal > 0

                        Rectangle {
                            color: ColorsService.m3Colors.m3Primary
                            implicitHeight: 8
                            implicitWidth: 8
                            radius: 2
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Used")
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.DemiBold
                            text: SystemUsageService.formatKiB(SystemUsageService.memUsed)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small
                        visible: SystemUsageService.memTotal > 0

                        Rectangle {
                            color: ColorsService.m3Colors.m3OutlineVariant
                            implicitHeight: 8
                            implicitWidth: 8
                            radius: 2
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Available")
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.small
                            text: SystemUsageService.formatKiB(root.memoryAvailableKilobytes)
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        text: qsTr("Memory usage unavailable")
                        visible: SystemUsageService.memTotal <= 0
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
