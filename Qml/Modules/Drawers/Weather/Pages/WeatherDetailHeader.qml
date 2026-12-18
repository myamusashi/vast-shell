pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services.Theme

RowLayout {
    id: root

    property alias icon: iconItem.icon
    property alias title: titleItem.text

    signal         clicked

    Layout.fillWidth: true
    spacing: Appearance.spacing.normal
    width: parent ? parent.width : 0

    Icon {
        id: iconItem

        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.extraLarge
        icon: ""
        type: Icon.Material
    }

    StyledText {
        id: titleItem

        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.extraLarge
        text: ""
    }

    FloatingButton {
        id: closeButton

        Layout.alignment: Qt.AlignVCenter
        color: "transparent"
        icon.color: ColorsService.m3Colors.m3Red
        icon.name: "close"
        icon.size: Math.round(Appearance.fonts.size.large * 1.5)
        size: "regular"
        tooltipText: qsTr("Close")
        onClicked: root.clicked()
    }
}
