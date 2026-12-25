pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

RowLayout {
    id: root

    required property IconPair themedIcon
    required property string   heading

    property string            detail: ""
    property bool              warning: false

    Layout.fillWidth: true
    spacing: Appearance.spacing.smaller

    Rectangle {
        implicitHeight: Math.max(36, Appearance.fonts.size.larger + 12)
        implicitWidth: implicitHeight
        color: root.warning ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3PrimaryContainer
        radius: Appearance.rounding.small

        Icon {
            anchors.centerIn: parent
            color: root.warning ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnPrimaryContainer
            font.pixelSize: Appearance.fonts.size.larger
            themedIcon: root.themedIcon
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: root.heading
            wrapMode: Text.Wrap
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: root.detail
            visible: text !== ""
            wrapMode: Text.Wrap
        }
    }
}
