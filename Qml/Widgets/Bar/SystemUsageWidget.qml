pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.SystemMonitor
import qs.Services.Theme

Item {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property var                   notchController: null
    property real                  previewTargetX: 0
    property bool                  samplingRequested: false

    function                       syncPreviewAnchor(): void {
        if (root.notchController) {
            if (root.notchController.activeHoverPanel === "systemUsage")
                root.notchController.setPanelAnchorX("systemUsage", root.notchController.centerXOf(root));
        } else if (hoverHandler.hovered) {
            root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
        }
    }

    function                       updateSamplingRequest(requested: bool): void {
        if (root.samplingRequested === requested)
            return;
        root.samplingRequested = requested;
        SystemUsageService.summaryConsumerCount += requested ? 1 : -1;
    }

    implicitHeight: parent ? parent.height : 28
    implicitWidth: indicators.implicitWidth + Appearance.padding.small * 2
    Component.onCompleted: root.updateSamplingRequest(root.visible)
    Component.onDestruction: root.updateSamplingRequest(false)
    onVisibleChanged: root.updateSamplingRequest(root.visible)
    onWidthChanged: root.syncPreviewAnchor()
    onXChanged: root.syncPreviewAnchor()

    HoverHandler {
        id: hoverHandler

        enabled: root.visible && !GlobalStates.isSystemMonitorOpen
        onHoveredChanged: {
            if (!root.notchController) {
                root.syncPreviewAnchor();
            } else if (hovered) {
                root.notchController.enterSystemUsage(root.notchController.centerXOf(root));
            } else {
                root.notchController.leaveTrigger("systemUsage");
            }
        }
    }

    RippleMouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        layerRadius: 6
        onClicked: {
            if (root.notchController?.activeHoverPanel === "systemUsage")
                root.notchController.closeHoverImmediately();
            GlobalStates.isSystemMonitorOpen = true;
        }
    }

    TextMetrics {
        id: percentageMetrics

        font.pixelSize: Appearance.fonts.size.small
        text: qsTr("%1%").arg("100")
    }

    RowLayout {
        id: indicators

        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        Repeater {
            model: [IconMap.speed, IconMap.memory]

            RowLayout {
                id: metric

                required property int      index
                required property IconPair modelData

                spacing: 2

                Icon {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: metric.modelData
                    type: Icon.Material
                }

                StyledText {
                    Layout.preferredWidth: Math.ceil(percentageMetrics.advanceWidth)
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignRight
                    text: metric.index === 0 ? SystemMonitorMetrics.cpuUsageText : SystemMonitorMetrics.memoryUsageText
                }
            }
        }
    }

    SystemUsagePreview {
        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.previewTargetX
        triggerHovered: !root.notchController && hoverHandler.hovered
    }
}
