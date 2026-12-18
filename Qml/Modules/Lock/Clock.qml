pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

WrapperRectangle {
    id: root

    property alias clockLayout: clockLayout

    color: "transparent"

    RowLayout {
        id: clockLayout

        spacing: Appearance.spacing.normal

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: Qt.formatDateTime(Time.date, "ddd, d MMM")
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: 14
            Layout.preferredWidth: 1
            color: ColorsService.m3Colors.m3OutlineVariant
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.extraLarge
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
            text: Qt.formatDateTime(Time.date, "HH:mm")
        }
    }
}
