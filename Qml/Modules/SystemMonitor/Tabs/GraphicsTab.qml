pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme

import "../Components"

MonitorCard {
    id: root

    readonly property var monitorEntries: {
        const list = [];
        for (const name in HyprlandService.monitorData) {
            const monitor = HyprlandService.monitorData[name];
            list.push({
                name: name,
                description: monitor.description ?? "",
                resolution: monitor.resolution ?? "",
                scale: monitor.scale ?? 1,
                refreshRate: monitor.refreshRate ?? 0,
                colorManagementPreset: monitor.colorManagementPreset ?? ""
            });
        }
        return list;
    }

    title: qsTr("Display & Graphics")
    Component.onCompleted: SystemUsageService.ensureGraphicsInfoLoaded()

    InfoPair {
        label: qsTr("GPU")
        valueText: SystemUsageService.gpuName || qsTr("N/A")
    }

    GridLayout {
        Layout.fillWidth: true
        columnSpacing: Appearance.spacing.large
        columns: 2
        rowSpacing: Appearance.spacing.small

        InfoPair {
            label: qsTr("Vulkan")
            valueText: SystemUsageService.vulkanAvailable ? SystemUsageService.vulkanVersion : qsTr("Not available")
        }

        InfoPair {
            label: qsTr("OpenGL")
            valueText: SystemUsageService.openglAvailable ? SystemUsageService.openglVersion : qsTr("Not available")
        }

        InfoPair {
            label: qsTr("VA-API Driver")
            valueText: SystemUsageService.vaApiDriver || qsTr("N/A")
        }

        InfoPair {
            label: qsTr("OpenGL Vendor")
            valueText: SystemUsageService.openglVendor || qsTr("N/A")
        }
    }

    InfoPair {
        label: qsTr("OpenGL Renderer")
        valueText: SystemUsageService.openglRenderer || qsTr("N/A")
    }

    StyledText {
        Layout.topMargin: Appearance.spacing.small
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.large
        font.weight: Font.DemiBold
        text: qsTr("Connected Monitors")
    }

    Repeater {
        model: root.monitorEntries
        delegate: Rectangle {
            id: monitorDelegate

            required property var modelData

            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: monitorColumn.implicitHeight + Appearance.margin.normal * 2
            radius: Appearance.rounding.normal

            ColumnLayout {
                id: monitorColumn

                anchors.fill: parent
                anchors.margins: Appearance.margin.normal
                spacing: Appearance.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3Green
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: monitorDelegate.modelData.description || monitorDelegate.modelData.name
                }

                GridLayout {
                    Layout.fillWidth: true
                    columnSpacing: Appearance.spacing.large
                    columns: 2
                    rowSpacing: Appearance.spacing.small * 0.5

                    InfoPair {
                        label: qsTr("Resolution")
                        valueText: monitorDelegate.modelData.resolution
                    }

                    InfoPair {
                        label: qsTr("Refresh Rate")
                        valueText: monitorDelegate.modelData.refreshRate + " Hz"
                    }

                    InfoPair {
                        label: qsTr("Scale")
                        valueText: String(monitorDelegate.modelData.scale)
                    }

                    InfoPair {
                        label: qsTr("Color Management")
                        valueText: monitorDelegate.modelData.colorManagementPreset || qsTr("N/A")
                    }
                }
            }
        }
    }
}
