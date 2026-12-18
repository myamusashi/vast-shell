pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Weather

ColumnLayout {
    id: root

    Layout.alignment: Qt.AlignTop | Qt.AlignLeft
    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnBackground
        elide: Text.ElideRight
        font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 1.5)
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 24
        text: Qt.formatDateTime(Time.date, "h:mm:ss ap")
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3Primary
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.large
        font.weight: 700
        text: Qt.formatDate(CelestialProgress.now, "dddd")
    }

    StyledText {
        Layout.fillWidth: true
        color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.6)
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        text: Qt.formatDate(CelestialProgress.now, "d MMMM yyyy")
    }
}
