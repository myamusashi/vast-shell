pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

ColumnLayout {
    Layout.alignment: Qt.AlignCenter
    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    StyledText {
        Layout.alignment: Qt.AlignCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Math.round(Appearance.fonts.size.large * 1.5)
        font.weight: Font.DemiBold
        text: qsTr("Internet")
    }

    StyledText {
        Layout.alignment: Qt.AlignCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Tap/click a network to connect")
        wrapMode: Text.WordWrap
    }
}
