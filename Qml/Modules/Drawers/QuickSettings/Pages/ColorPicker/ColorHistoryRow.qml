pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

ColumnLayout {
    id: root

    required property var  entry
    required property bool expanded

    signal                 conversionPicked(string formatKey)
    signal                 hoveredChanged(bool hovered)
    signal                 quickCopyRequested
    signal                 toggled

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    spacing: 4

    HoverHandler {
        id: entryHover

        onHoveredChanged: root.hoveredChanged(hovered)
    }

    StyledRect {
        id: headerRow

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredHeight: 34
        border.color: root.expanded || rowMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.5) : "transparent"
        border.width: 1
        color: root.expanded || rowMouse.containsMouse ? ColorsService.m3Colors.m3SurfaceContainerHighest : Qt.alpha(ColorsService.m3Colors.m3SurfaceContainer, 0.55)
        radius: Appearance.rounding.small

        MouseArea {
            id: rowMouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: root.toggled()
        }

        RowLayout {

            anchors {
                fill: parent
                leftMargin: Appearance.padding.small
                rightMargin: Appearance.padding.small
            }

            spacing: Appearance.spacing.small

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 16
                Layout.preferredWidth: 16
                border.color: root.entry.isLight ? Qt.alpha("#000000", 0.25) : Qt.alpha("#FFFFFF", 0.3)
                border.width: 1
                color: root.entry.color
                radius: width / 2
            }

            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.family: Fonts.mono
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: root.entry.formatted
            }

            StyledRect {
                Layout.alignment: Qt.AlignVCenter
                color: quickCopyMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.16) : "transparent"
                implicitHeight: 22
                implicitWidth: 22
                opacity: entryHover.hovered ? 1 : 0
                radius: Appearance.rounding.small

                Icon {
                    anchors.centerIn: parent
                    color: quickCopyMouse.containsMouse ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: IconMap.contentCopy
                }

                MouseArea {
                    id: quickCopyMouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.quickCopyRequested()
                }
            }

            Icon {
                Layout.alignment: Qt.AlignVCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                themedIcon: root.expanded ? IconMap.expandLess : IconMap.expandMore
            }
        }
    }

    StyledRect {
        id: conversionsCard

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
        border.width: 1
        color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerLow, 0.9)
        implicitHeight: conversionsColumn.implicitHeight + Appearance.padding.small * 2
        radius: Appearance.rounding.small
        visible: root.expanded

        ColumnLayout {
            id: conversionsColumn

            anchors {
                left: parent.left
                margins: Appearance.padding.small
                right: parent.right
                top: parent.top
            }

            spacing: 2

            Repeater {
                model: root.entry.conversions ?? []
                delegate: StyledRect {
                    id: conversionRow

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 26
                    color: conversionMouse.containsMouse ? ColorsService.m3Colors.m3SurfaceContainerHighest : "transparent"
                    radius: Appearance.rounding.small

                    RowLayout {

                        anchors {
                            fill: parent
                            leftMargin: 4
                            rightMargin: 4
                        }

                        spacing: 6

                        StyledRect {
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: 42
                            color: ColorsService.m3Colors.m3SecondaryContainer
                            implicitHeight: badgeText.implicitHeight + 2
                            radius: Appearance.rounding.small

                            StyledText {
                                id: badgeText

                                anchors.centerIn: parent
                                color: ColorsService.m3Colors.m3OnSecondaryContainer
                                font.family: Fonts.mono
                                font.pixelSize: Math.max(9, Appearance.fonts.size.small - 2)
                                font.weight: Font.Bold
                                text: conversionRow.modelData.label
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.family: Fonts.mono
                            font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                            text: conversionRow.modelData.value
                        }

                        Icon {
                            Layout.alignment: Qt.AlignVCenter
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.small
                            opacity: conversionMouse.containsMouse ? 1 : 0
                            themedIcon: IconMap.contentCopy
                        }
                    }

                    MouseArea {
                        id: conversionMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: root.conversionPicked(conversionRow.modelData.formatKey)
                    }
                }
            }
        }
    }
}
