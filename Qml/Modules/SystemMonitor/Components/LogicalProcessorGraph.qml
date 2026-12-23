pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

CpuUsageGraph {
    id: root

    required property int coreId
    required property int frequencyMegahertz
    required property int usagePercent

    property bool         compact: false

    border.color: hoverHandler.hovered ? ColorsService.m3Colors.m3Green : ColorsService.m3Colors.m3OutlineVariant
    fillColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.24)
    gridLines: root.compact ? 2 : 3
    lineColor: ColorsService.m3Colors.m3Green
    lineWidth: root.compact ? 1.5 : 1.8
    radius: root.compact ? Math.max(6, Appearance.rounding.small - 4) : Appearance.rounding.small
    Behavior on border.color {
        CAnim {}
    }

    HoverHandler {
        id: hoverHandler
    }

    RowLayout {

        anchors {
            left: parent.left
            leftMargin: Appearance.margin.small
            right: parent.right
            rightMargin: Appearance.margin.small
            top: parent.top
            topMargin: root.compact ? 3 : Appearance.margin.smaller
        }

        spacing: root.compact ? 2 : Appearance.spacing.smaller
        z: 1

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: root.compact ? Math.max(9, Appearance.fonts.size.small - 2) : Appearance.fonts.size.small
            font.weight: Font.Medium
            text: root.compact ? qsTr("C%1").arg(root.coreId) : qsTr("CPU %1").arg(root.coreId)
        }

        Item {
            Layout.fillWidth: true
        }

        StyledText {
            color: root.usagePercent > 0 ? ColorsService.m3Colors.m3OnSurface : ColorsService.m3Colors.m3OnSurfaceVariant
            font.family: Fonts.mono
            font.pixelSize: root.compact ? Math.max(9, Appearance.fonts.size.small - 2) : Appearance.fonts.size.small
            font.weight: Font.DemiBold
            text: `${root.usagePercent}%`
        }
    }

    Rectangle {

        anchors {
            bottom: parent.bottom
            bottomMargin: Appearance.margin.smaller
            right: parent.right
            rightMargin: Appearance.margin.small
        }

        color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainer, 0.78)
        implicitHeight: frequencyText.implicitHeight + 2
        implicitWidth: frequencyText.implicitWidth + 8
        radius: Appearance.rounding.small
        visible: !root.compact && root.frequencyMegahertz > 0
        z: 1

        StyledText {
            id: frequencyText

            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.family: Fonts.mono
            font.pixelSize: Math.max(9, Appearance.fonts.size.small - 1)
            text: `${root.frequencyMegahertz} MHz`
        }
    }
}
