pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

RowLayout {
    id: infoPair

    property alias label: pairLabel.text
    property alias valueText: pairValue.text

    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    StyledText {
        id: pairLabel

        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
    }

    Item {
        Layout.fillWidth: true
    }

    StyledText {
        id: pairValue

        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignRight
        wrapMode: Text.WordWrap
    }
}
