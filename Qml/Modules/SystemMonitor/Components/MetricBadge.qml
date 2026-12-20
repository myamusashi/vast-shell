pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Rectangle {
    id: badge

    property color accentColor: ColorsService.m3Colors.m3Primary
    property alias label: badgeLabel.text
    property alias valueText: badgeValue.text

    color: ColorsService.m3Colors.m3SurfaceContainer
    implicitHeight: badgeLayout.implicitHeight + Appearance.margin.small * 2
    implicitWidth: badgeLayout.implicitWidth + Appearance.margin.normal * 2
    radius: Appearance.rounding.small

    ColumnLayout {
        id: badgeLayout

        anchors.centerIn: parent
        spacing: 1

        StyledText {
            id: badgeLabel

            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
        }

        StyledText {
            id: badgeValue

            Layout.alignment: Qt.AlignHCenter
            color: badge.accentColor
            font.family: Fonts.mono
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
        }
    }
}
