pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

RowLayout {
    id: legendItem

    property alias label: legendLabel.text
    property color swatchColor: ColorsService.m3Colors.m3Primary
    property alias valueText: legendValue.text

    spacing: Appearance.spacing.small

    Rectangle {
        color: legendItem.swatchColor
        implicitHeight: 12
        implicitWidth: 12
        radius: 3
    }

    StyledText {
        id: legendLabel

        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
    }

    StyledText {
        id: legendValue

        color: ColorsService.m3Colors.m3OnSurface
        font.family: Fonts.mono
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
    }
}
