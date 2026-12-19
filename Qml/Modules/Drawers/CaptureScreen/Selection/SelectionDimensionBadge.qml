pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: root

    required property int outputHeight
    required property int outputWidth

    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.7)
    border.width: 1
    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.94)
    implicitHeight: badgeLabel.implicitHeight + Appearance.padding.small * 2
    implicitWidth: badgeLabel.implicitWidth + Appearance.padding.normal * 2
    radius: Appearance.rounding.full

    StyledText {
        id: badgeLabel

        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3OnSurface
        font.family: Fonts.mono
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        text: `${root.outputWidth} × ${root.outputHeight}`
    }
}
