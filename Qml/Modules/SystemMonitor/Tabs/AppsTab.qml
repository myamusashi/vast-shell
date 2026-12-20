pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

import "../Components"

MonitorCard {
    id: root

    readonly property var appCounts: {
        let graphicalCount = 0;
        let terminalCount  = 0;
        const entries      = DesktopEntries.applications.values;
        for (let index = 0; index < entries.length; index++) {
            if (entries[index].runInTerminal)
                terminalCount++;
            else
                graphicalCount++;
        }
        return {
            graphical: graphicalCount,
            terminal: terminalCount
        };
    }
    readonly property int totalApps: appCounts.graphical + appCounts.terminal

    title: qsTr("Installed Applications")

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.large

        Item {
            Layout.preferredHeight: 160
            Layout.preferredWidth: 160

            ShaderEffect {
                property color    activeColor: ColorsService.m3Colors.m3Green
                property real     maxSweepDeg: 360
                property real     progress: root.totalApps > 0 ? root.appCounts.graphical / root.totalApps : 0
                property real     radius: Math.max(0, Math.min(width, height) / 2 - 20)
                property vector2d resolution: Qt.vector2d(width, height)
                property real     startAngleDeg: -90
                property real     strokeWidth: 28
                property color    trackColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.45)

                anchors.fill: parent
                blending: true
                fragmentShader: Paths.projectRoot + "/Assets/shaders/arcGauge.frag.qsb"
            }

            StyledText {
                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.family: Fonts.mono
                font.pixelSize: Appearance.fonts.size.extraLarge
                font.weight: Font.DemiBold
                text: String(root.totalApps)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    text: qsTr("Total Installed")
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledText {
                    color: ColorsService.m3Colors.m3Green
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.extraLarge
                    font.weight: Font.DemiBold
                    text: String(root.totalApps)
                }
            }

            UsageBar {
                Layout.fillWidth: true
                barHeight: 12
                fillColor: ColorsService.m3Colors.m3Green
                ratio: root.totalApps > 0 ? root.appCounts.graphical / root.totalApps : 0
            }

            LegendValue {
                label: qsTr("Graphical User Interfaces")
                swatchColor: ColorsService.m3Colors.m3Green
                valueText: qsTr("%1 apps").arg(root.appCounts.graphical)
            }

            LegendValue {
                label: qsTr("Terminal User Interfaces")
                swatchColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.45)
                valueText: qsTr("%1 apps").arg(root.appCounts.terminal)
            }
        }
    }
}
