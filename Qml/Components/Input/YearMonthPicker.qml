pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Theme
import qs.Core.Utils

Control {
    id: root

    property int currentMonth
    property int currentYear
    property int startYear: currentYear - 10

    signal       monthPicked(int month)
    signal       yearPicked(int year)

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.margin.normal
        spacing: Appearance.spacing.normal * 0.5

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 36

            StyledRect {
                id: prevDecadeButton

                Layout.preferredHeight: 32
                Layout.preferredWidth: 32
                color: "transparent"
                radius: Appearance.rounding.full

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.chevronLeft
                }

                RippleMouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.startYear = Math.max(1900, root.startYear - 10)
                }

                Tooltip {
                    anchorItem: prevDecadeButton
                    text: qsTr("Previous decade (%1 – %2)").arg(Math.max(1900, root.startYear - 10)).arg(Math.max(1900, root.startYear - 10) + 9)
                }
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.medium
                font.weight: 600
                horizontalAlignment: Text.AlignHCenter
                text: root.startYear + " \u2013 " + (root.startYear + 9)
            }

            StyledRect {
                id: nextDecadeButton

                Layout.preferredHeight: 32
                Layout.preferredWidth: 32
                color: "transparent"
                radius: Appearance.rounding.full

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.chevronRight
                }

                RippleMouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.startYear += 10
                }

                Tooltip {
                    anchorItem: nextDecadeButton
                    text: qsTr("Next decade (%1 – %2)").arg(root.startYear + 10).arg(root.startYear + 19)
                }
            }
        }

        GridLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            columnSpacing: 2
            columns: 5
            rowSpacing: 2
            rows: 2

            Repeater {
                model: 10
                delegate: StyledRect {
                    id: yearDelegate

                    required property int index

                    readonly property int year: root.startYear + index

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    color: year === root.currentYear ? ColorsService.m3Colors.m3PrimaryContainer : "transparent"
                    radius: Appearance.rounding.small

                    RippleMouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.yearPicked(yearDelegate.year)
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: yearDelegate.year === root.currentYear ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.medium
                        font.weight: yearDelegate.year === root.currentYear ? 700 : 400
                        text: yearDelegate.year
                    }
                }
            }
        }

        GridLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            columnSpacing: 2
            columns: 4
            rowSpacing: 2
            rows: 3

            Repeater {
                model: 12
                delegate: StyledRect {
                    id: monthDelegate

                    required property int index

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    color: {
                        if (index === root.currentMonth)
                            return ColorsService.m3Colors.m3PrimaryContainer;
                        return "transparent";
                    }
                    radius: Appearance.rounding.small

                    RippleMouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.monthPicked(monthDelegate.index)
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: {
                            if (monthDelegate.index === root.currentMonth)
                                return ColorsService.m3Colors.m3OnPrimaryContainer;
                            return ColorsService.m3Colors.m3OnSurface;
                        }
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: monthDelegate.index === root.currentMonth ? 600 : 400
                        text: Qt.locale().monthName(monthDelegate.index, Locale.ShortFormat)
                    }
                }
            }
        }
    }
}
