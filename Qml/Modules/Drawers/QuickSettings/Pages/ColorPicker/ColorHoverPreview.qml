pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

ColumnLayout {
    id: root

    required property var entry

    Layout.alignment: Qt.AlignVCenter
    Layout.maximumWidth: 120
    Layout.minimumWidth: 112
    Layout.preferredWidth: 116
    spacing: Appearance.spacing.small
    visible: entry !== null

    Rectangle {
        id: circlePreview

        Layout.alignment: Qt.AlignHCenter
        Layout.preferredHeight: 68
        Layout.preferredWidth: 68
        border.color: root.entry && root.entry.isLight ? Qt.alpha("#000000", 0.22) : Qt.alpha("#FFFFFF", 0.3)
        border.width: 2
        color: root.entry ? root.entry.color : "transparent"
        radius: width / 2
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.family: Fonts.mono
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        text: root.entry ? root.entry.formatted : ""
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.family: Fonts.mono
        font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
        horizontalAlignment: Text.AlignHCenter
        text: root.entry ? root.entry.secondary : ""
    }
}
