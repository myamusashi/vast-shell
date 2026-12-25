pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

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
                activeFocusOnTab: true
                color: "transparent"
                radius: prevArea.isPressed ? Appearance.rounding.smallToken : Appearance.rounding.full
                Behavior on radius {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
                Keys.onReturnPressed: event => {
                    root.startYear = Math.max(1900, root.startYear - 10);
                    event.accepted = true;
                }
                Keys.onSpacePressed: event => {
                    root.startYear = Math.max(1900, root.startYear - 10);
                    event.accepted = true;
                }

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.chevronLeft
                }

                RippleMouseArea {
                    id: prevArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    isFocused: prevDecadeButton.activeFocus
                    layerColor: ColorsService.m3Colors.m3OnSurfaceVariant
                    layerRadius: prevDecadeButton.radius
                    rippleColor: ColorsService.m3Colors.m3OnSurfaceVariant
                    onClicked: root.startYear = Math.max(1900, root.startYear - 10)
                }

                FocusRing {
                    active: prevDecadeButton.activeFocus
                    radius: prevDecadeButton.radius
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
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                text: root.startYear + " \u2013 " + (root.startYear + 9)
            }

            StyledRect {
                id: nextDecadeButton

                Layout.preferredHeight: 32
                Layout.preferredWidth: 32
                activeFocusOnTab: true
                color: "transparent"
                radius: nextArea.isPressed ? Appearance.rounding.smallToken : Appearance.rounding.full
                Behavior on radius {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
                Keys.onReturnPressed: event => {
                    root.startYear += 10;
                    event.accepted = true;
                }
                Keys.onSpacePressed: event => {
                    root.startYear += 10;
                    event.accepted = true;
                }

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.chevronRight
                }

                RippleMouseArea {
                    id: nextArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    isFocused: nextDecadeButton.activeFocus
                    layerColor: ColorsService.m3Colors.m3OnSurfaceVariant
                    layerRadius: nextDecadeButton.radius
                    rippleColor: ColorsService.m3Colors.m3OnSurfaceVariant
                    onClicked: root.startYear += 10
                }

                FocusRing {
                    active: nextDecadeButton.activeFocus
                    radius: nextDecadeButton.radius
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

                    required property int  index

                    readonly property bool isSelected: year === root.currentYear
                    readonly property int  year: root.startYear + index

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    activeFocusOnTab: true
                    color: isSelected ? ColorsService.m3Colors.m3PrimaryContainer : "transparent"
                    radius: yearArea.isPressed ? Appearance.rounding.extraSmall : (isSelected ? Appearance.rounding.full : Appearance.rounding.smallToken)
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                    Behavior on radius {
                        SpatialAnim {
                            speed: SpatialAnim.Fast
                        }
                    }
                    Keys.onReturnPressed: event => {
                        root.yearPicked(yearDelegate.year);
                        event.accepted = true;
                    }
                    Keys.onSpacePressed: event => {
                        root.yearPicked(yearDelegate.year);
                        event.accepted = true;
                    }

                    RippleMouseArea {
                        id: yearArea

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        isFocused: yearDelegate.activeFocus
                        layerColor: yearDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        layerRadius: yearDelegate.radius
                        rippleColor: yearDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        onClicked: root.yearPicked(yearDelegate.year)
                    }

                    FocusRing {
                        active: yearDelegate.activeFocus
                        inset: true
                        radius: yearDelegate.radius
                        thickness: 2
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: yearDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.medium
                        font.weight: yearDelegate.isSelected ? Font.Bold : Font.Normal
                        grade: yearDelegate.isSelected ? 40 : 0
                        text: yearDelegate.year
                        Behavior on color {
                            CAnim {
                                speed: CAnim.Fast
                            }
                        }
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

                    required property int  index

                    readonly property bool isSelected: index === root.currentMonth

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    activeFocusOnTab: true
                    color: isSelected ? ColorsService.m3Colors.m3PrimaryContainer : "transparent"
                    radius: monthArea.isPressed ? Appearance.rounding.extraSmall : (isSelected ? Appearance.rounding.full : Appearance.rounding.smallToken)
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                    Behavior on radius {
                        SpatialAnim {
                            speed: SpatialAnim.Fast
                        }
                    }
                    Keys.onReturnPressed: event => {
                        root.monthPicked(monthDelegate.index);
                        event.accepted = true;
                    }
                    Keys.onSpacePressed: event => {
                        root.monthPicked(monthDelegate.index);
                        event.accepted = true;
                    }

                    RippleMouseArea {
                        id: monthArea

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        isFocused: monthDelegate.activeFocus
                        layerColor: monthDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        layerRadius: monthDelegate.radius
                        rippleColor: monthDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        onClicked: root.monthPicked(monthDelegate.index)
                    }

                    FocusRing {
                        active: monthDelegate.activeFocus
                        inset: true
                        radius: monthDelegate.radius
                        thickness: 2
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: monthDelegate.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: monthDelegate.isSelected ? Font.DemiBold : Font.Normal
                        grade: monthDelegate.isSelected ? 40 : 0
                        text: Qt.locale().monthName(monthDelegate.index, Locale.ShortFormat)
                        Behavior on color {
                            CAnim {
                                speed: CAnim.Fast
                            }
                        }
                    }
                }
            }
        }
    }
}
