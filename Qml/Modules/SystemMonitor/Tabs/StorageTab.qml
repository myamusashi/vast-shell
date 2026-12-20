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

MonitorCard {
    id: root

    readonly property real totalStorageKiB: SystemUsageService.storageFree + SystemUsageService.storageSystem + SystemUsageService.storageAppsData

    function               formatStoragePercent(part: real, total: real): string {
        if (total <= 0)
            return "0%";
        return Math.round((part / total) * 100) + "%";
    }

    title: qsTr("Storage & Filesystems")

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.large

        CircularGauge {
            circleColor: ColorsService.m3Colors.m3Primary
            implicitHeight: 96
            implicitWidth: 96
            text: value + "%"
            textSize: Appearance.fonts.size.medium
            value: Math.round(SystemUsageService.diskPercent)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: SystemUsageService.diskUsedGiB.toFixed(0) + qsTr(" GiB used")
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.normal
                    text: (SystemUsageService.diskTotal / 1048576).toFixed(0) + qsTr(" GiB total")
                }
            }

            StorageSegmentedBar {
                Layout.fillWidth: true
                appsValue: SystemUsageService.storageAppsData
                freeValue: SystemUsageService.storageFree
                systemValue: SystemUsageService.storageSystem
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                LegendValue {
                    Layout.fillWidth: true
                    label: qsTr("Root (%1)").arg(root.formatStoragePercent(SystemUsageService.storageAppsData, root.totalStorageKiB))
                    swatchColor: ColorsService.m3Colors.m3Primary
                    valueText: SystemUsageService.formatKiB(SystemUsageService.storageAppsData)
                }

                LegendValue {
                    Layout.fillWidth: true
                    label: qsTr("Boot (%1)").arg(root.formatStoragePercent(SystemUsageService.storageSystem, root.totalStorageKiB))
                    swatchColor: ColorsService.m3Colors.m3Tertiary
                    valueText: SystemUsageService.formatKiB(SystemUsageService.storageSystem)
                }

                LegendValue {
                    Layout.fillWidth: true
                    label: qsTr("Free (%1)").arg(root.formatStoragePercent(SystemUsageService.storageFree, root.totalStorageKiB))
                    swatchColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                    valueText: SystemUsageService.formatKiB(SystemUsageService.storageFree)
                }
            }
        }
    }

    StyledText {
        Layout.topMargin: Appearance.spacing.small
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.large
        font.weight: Font.DemiBold
        text: qsTr("Internal Storage")
    }

    GridLayout {
        Layout.fillWidth: true
        columnSpacing: Appearance.spacing.normal
        columns: 2
        rowSpacing: Appearance.spacing.normal

        Repeater {
            model: SystemUsageService.filesystems
            delegate: Rectangle {
                id: filesystemDelegate

                required property string deviceName
                required property string filesystemType
                required property string formattedFree
                required property string formattedTotal
                required property string formattedUsed
                required property string mountPoint
                required property real   totalKiB
                required property real   usedKiB

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: filesystemColumn.implicitHeight + Appearance.margin.normal * 2
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: filesystemColumn

                    anchors.fill: parent
                    anchors.margins: Appearance.margin.normal
                    spacing: Appearance.spacing.small

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: filesystemDelegate.mountPoint || filesystemDelegate.deviceName
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.small
                            text: filesystemDelegate.deviceName
                            visible: filesystemDelegate.deviceName !== "" && filesystemDelegate.mountPoint !== ""
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            color: ColorsService.m3Colors.m3SecondaryContainer
                            implicitHeight: filesystemTypeText.implicitHeight + 6
                            implicitWidth: filesystemTypeText.implicitWidth + 14
                            radius: Appearance.rounding.small
                            visible: filesystemDelegate.filesystemType !== ""

                            StyledText {
                                id: filesystemTypeText

                                anchors.centerIn: parent
                                color: ColorsService.m3Colors.m3OnSecondaryContainer
                                font.family: Fonts.mono
                                font.pixelSize: Appearance.fonts.size.small
                                text: filesystemDelegate.filesystemType
                            }
                        }
                    }

                    UsageBar {
                        Layout.fillWidth: true
                        barHeight: 10
                        fillColor: ColorsService.m3Colors.m3Primary
                        ratio: filesystemDelegate.totalKiB > 0 ? filesystemDelegate.usedKiB / filesystemDelegate.totalKiB : 0
                        visible: filesystemDelegate.usedKiB > 0 || filesystemDelegate.totalKiB > 0
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Used: %1").arg(filesystemDelegate.formattedUsed)
                            visible: filesystemDelegate.formattedUsed !== ""
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Free: %1 · Total: %2").arg(filesystemDelegate.formattedFree).arg(filesystemDelegate.formattedTotal)
                            visible: filesystemDelegate.formattedTotal !== ""
                        }
                    }
                }
            }
        }
    }
}
