pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme

ColumnLayout {
    id: root

    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: 40
            Layout.preferredWidth: 40
            color: ColorsService.m3Colors.m3PrimaryContainer
            radius: Appearance.rounding.full

            Icon {
                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnPrimaryContainer
                font.pixelSize: Appearance.fonts.size.larger
                themedIcon: PinentryService.headerIcon
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.Bold
                    text: PinentryService.headingTitle
                    textFormat: Text.PlainText
                }

                StyledRect {
                    color: ColorsService.m3Colors.m3SecondaryContainer
                    implicitHeight: badgeLabel.implicitHeight + 4
                    implicitWidth: badgeLabel.implicitWidth + 12
                    radius: Appearance.rounding.small

                    StyledText {
                        id: badgeLabel

                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSecondaryContainer
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: PinentryService.sourceBadgeText
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }

    Flickable {
        id: descriptionScroller

        Layout.fillWidth: true
        Layout.maximumHeight: 160
        Layout.preferredHeight: Math.min(160, descriptionTextItem.implicitHeight)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: descriptionTextItem.implicitHeight
        contentWidth: width
        visible: PinentryService.descriptionText !== ""

        StyledText {
            id: descriptionTextItem

            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: PinentryService.descriptionText
            textFormat: Text.PlainText
            width: descriptionScroller.width
            wrapMode: Text.Wrap
        }
    }
}
