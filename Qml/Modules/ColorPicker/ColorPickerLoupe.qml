pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Vast.Capture

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: root

    required property bool                  active
    required property ColorPickerController controller
    required property point                 loupePosition

    readonly property int                   cardPadding: Appearance.padding.small
    readonly property int                   viewportSize: 154

    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.85)
    border.width: 1
    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.96)
    implicitHeight: contentColumn.implicitHeight + cardPadding * 2
    implicitWidth: Math.max(viewportSize, 232) + cardPadding * 2
    radius: Appearance.rounding.normal
    visible: active
    x: loupePosition.x
    y: loupePosition.y

    ColumnLayout {
        id: contentColumn

        anchors {
            left: parent.left
            margins: root.cardPadding
            right: parent.right
            top: parent.top
        }

        spacing: Appearance.spacing.small

        ClippingRectangle {
            id: magnifierFrame

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: root.viewportSize
            Layout.preferredWidth: root.viewportSize
            border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.65)
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainerLowest
            radius: Appearance.rounding.small

            ColorMagnifierView {
                active: root.active
                anchors.fill: parent
                controller: root.controller
                gridColor: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.16)
            }

            CornerBadge {

                anchors {
                    bottom: parent.bottom
                    bottomMargin: 4
                    left: parent.left
                    leftMargin: 4
                }

                text: `${root.controller.pixelX},${root.controller.pixelY}`
            }

            CornerBadge {

                anchors {
                    bottom: parent.bottom
                    bottomMargin: 4
                    right: parent.right
                    rightMargin: 4
                }

                text: `${root.controller.gridDimension}×${root.controller.gridDimension}`
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Rectangle {
                id: colorSwatch

                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 34
                Layout.preferredWidth: 34
                border.color: root.controller.isLightColor ? Qt.alpha("#000000", 0.25) : Qt.alpha("#FFFFFF", 0.3)
                border.width: 1.5
                color: root.controller.hoveredColor
                radius: width / 2
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        color: ColorsService.m3Colors.m3OnSurface
                        elide: Text.ElideRight
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: root.controller.formattedColor
                    }

                    StyledRect {
                        Layout.alignment: Qt.AlignVCenter
                        color: ColorsService.m3Colors.m3SecondaryContainer
                        implicitHeight: formatBadgeText.implicitHeight + 2
                        implicitWidth: formatBadgeText.implicitWidth + 8
                        radius: Appearance.rounding.small

                        StyledText {
                            id: formatBadgeText

                            anchors.centerIn: parent
                            color: ColorsService.m3Colors.m3OnSecondaryContainer
                            font.family: Fonts.mono
                            font.pixelSize: Math.max(9, Appearance.fonts.size.small - 2)
                            font.weight: Font.Bold
                            text: root.controller.formatLabel
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.family: Fonts.mono
                    font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                    text: root.controller.secondarySummary
                }
            }
        }
    }

    component CornerBadge: StyledRect {
        id: badge

        required property string text

        color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerLowest, 0.82)
        implicitHeight: badgeLabel.implicitHeight + 2
        implicitWidth: badgeLabel.implicitWidth + 8
        radius: Appearance.rounding.small

        StyledText {
            id: badgeLabel

            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3OnSurface
            font.family: Fonts.mono
            font.pixelSize: Math.max(9, Appearance.fonts.size.small - 2)
            text: badge.text
        }
    }
}
