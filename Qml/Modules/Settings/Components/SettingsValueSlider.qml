pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

RowLayout {
    id: root

    property real   displayScale: 1
    property alias  from: slider.from
    property alias  popupDecimals: slider.popupDecimals
    property alias  showValuePopup: slider.showValuePopup
    property alias  snapEnabled: slider.snapEnabled
    property alias  stepSize: slider.stepSize
    property string suffix: ""
    property alias  to: slider.to
    property alias  value: slider.value

    signal          moved

    function        formatValue(amount: real): string {
        return (amount * displayScale).toFixed(displayScale === 1 ? popupDecimals : 0) + suffix;
    }

    spacing: Appearance.spacing.small

    SettingsSlider {
        id: slider

        Layout.preferredWidth: 180
        emptyRectColor: enabled ? ColorsService.m3Colors.m3SurfaceContainerHighest : ColorsService.m3Colors.m3OnSurface
        emptyRectOpacity: enabled ? 1 : 0.12
        filledRectColor: enabled ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
        filledRectOpacity: enabled ? 1 : 0.38
        handleColor: enabled ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3InverseOnSurface
        handleOpacity: enabled ? 1 : 0.38
        popupValueFormat: amount => root.formatValue(amount)
        onMoved: root.moved()
    }

    StyledText {
        Layout.preferredWidth: Math.max(64, 5 * Appearance.fonts.size.medium)
        color: root.enabled ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignRight
        text: root.formatValue(slider.value)
    }
}
