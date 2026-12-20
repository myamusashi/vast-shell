pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme
import qs.Widgets.Bar

import "../Components"

MonitorCard {
    id: root

    readonly property string batteryRemaining: FormatTimeUtils.formatBattery(UPower.displayDevice.timeToEmpty ?? 0)

    title: qsTr("Battery")

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        BatteryWidget {
            heightBattery: 24
            showTooltip: false
            widthBattery: 44
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: Appearance.spacing.small

                StyledText {
                    color: ColorsService.m3Colors.m3Green
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: (UPower.displayDevice.percentage * 100).toFixed(0) + "%"
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: BatteryService.charging ? qsTr("Charging") : qsTr("Discharging")
                }
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Remaining: %1").arg(root.batteryRemaining)
            }
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Green
            label: qsTr("Temp")
            valueText: SystemUsageService.batteryTemp + "°C"
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Primary
            label: qsTr("Health")
            valueText: BatteryService.overallBatteryHealth + "%"
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Secondary
            label: qsTr("Technology")
            valueText: SystemUsageService.batteryTechnologies || qsTr("Unknown")
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Tertiary
            label: qsTr("Voltage")
            valueText: UPower.displayDevice.energyCapacity + " V"
        }
    }

    UsageBar {
        Layout.fillWidth: true
        barHeight: 12
        fillColor: ColorsService.m3Colors.m3Green
        ratio: UPower.displayDevice.percentage
    }

    GridLayout {
        Layout.fillWidth: true
        columnSpacing: Appearance.spacing.normal
        columns: 2
        rowSpacing: Appearance.spacing.normal

        Repeater {
            model: BatteryService.batteries
            delegate: Rectangle {
                id: batteryDelegate

                required property var  modelData

                readonly property real capacityRatio: (modelData?.designCapacity ?? 0) > 0 ? (modelData.currentCapacity / modelData.designCapacity) : 0

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: batteryUnitColumn.implicitHeight + Appearance.margin.normal * 2
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: batteryUnitColumn

                    anchors.fill: parent
                    anchors.margins: Appearance.margin.normal
                    spacing: Appearance.spacing.small

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: batteryDelegate.modelData?.name ?? qsTr("Battery")
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3Green
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: qsTr("Health: %1%").arg(batteryDelegate.modelData?.health ?? 0)
                        }
                    }

                    UsageBar {
                        Layout.fillWidth: true
                        barHeight: 8
                        fillColor: ColorsService.m3Colors.m3Green
                        ratio: batteryDelegate.capacityRatio
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Current: %1").arg(BatteryService.formatCapacity(batteryDelegate.modelData?.currentCapacity ?? 0))
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("Design: %1").arg(BatteryService.formatCapacity(batteryDelegate.modelData?.designCapacity ?? 0))
                        }
                    }
                }
            }
        }
    }
}
