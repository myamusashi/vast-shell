pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.SystemMonitor
import qs.Services.Theme
import qs.Core.Utils

Rectangle {
    id: root

    required property int  sortColumn
    required property bool sortDescending

    signal                 sortRequested(int column)

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerHigh
    implicitHeight: ProcessTableMetrics.headerHeight

    RowLayout {

        anchors {
            bottom: parent.bottom
            left: parent.left
            leftMargin: Appearance.margin.normal
            right: parent.right
            rightMargin: Appearance.margin.normal + 6
            top: parent.top
        }

        spacing: Appearance.spacing.normal

        Repeater {
            model: ProcessTableMetrics.tableColumns
            delegate: Item {
                id: headerCell

                required property var  modelData

                readonly property bool isActive: root.sortColumn === modelData.column

                Layout.fillHeight: true
                Layout.fillWidth: modelData.fill
                Layout.maximumWidth: modelData.fill ? Number.POSITIVE_INFINITY : modelData.width
                Layout.minimumWidth: modelData.fill ? ProcessTableMetrics.commandMinimumWidth : modelData.width
                Layout.preferredWidth: modelData.fill ? 0 : modelData.width

                Rectangle {
                    id: headerButton

                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, headerHover.hovered ? 0.1 : 0)
                    height: labelRow.implicitHeight + ProcessTableMetrics.headerButtonVerticalPadding * 2
                    radius: 6
                    width: Math.min(parent.width + ProcessTableMetrics.headerButtonHorizontalPadding * 2, labelRow.implicitWidth + ProcessTableMetrics.headerButtonHorizontalPadding * 2)
                    x: headerCell.modelData.alignRight ? (parent.width - width + ProcessTableMetrics.headerButtonHorizontalPadding) : -ProcessTableMetrics.headerButtonHorizontalPadding
                    Behavior on color {
                        CAnim {}
                    }

                    Row {
                        id: labelRow

                        anchors.centerIn: parent
                        spacing: 4

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: root.sortDescending ? IconMap.arrowDownward : IconMap.arrowUpward
                            visible: headerCell.isActive && headerCell.modelData.alignRight
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            color: headerCell.isActive ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: headerCell.isActive ? Font.Bold : Font.DemiBold
                            text: headerCell.modelData.label
                        }

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: root.sortDescending ? IconMap.arrowDownward : IconMap.arrowUpward
                            visible: headerCell.isActive && !headerCell.modelData.alignRight
                        }
                    }

                    HoverHandler {
                        id: headerHover

                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: root.sortRequested(headerCell.modelData.column)
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.actionsWidth
            Layout.minimumWidth: ProcessTableMetrics.actionsWidth
            Layout.preferredWidth: ProcessTableMetrics.actionsWidth
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignRight
            text: qsTr("Actions")
        }
    }

    Rectangle {

        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        color: ColorsService.m3Colors.m3OutlineVariant
        height: 1
    }
}
