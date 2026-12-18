pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    spacing: Appearance.spacing.small

    StyledText {
        Layout.alignment: Qt.AlignCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.large * 1.5
        font.weight: Font.DemiBold
        text: qsTr("Bluetooth")
    }

    StyledText {
        Layout.alignment: Qt.AlignCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        text: BluetoothService.headerSubtitle
        wrapMode: Text.WordWrap
    }
}
