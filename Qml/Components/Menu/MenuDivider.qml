import QtQuick

import qs.Core.Configs
import qs.Services.Theme

Rectangle {
    id: root

    readonly property real horizontalInset: Appearance.margin.larger

    color: ColorsService.m3Colors.m3OutlineVariant
    implicitHeight: 1
    width: parent ? parent.width - root.horizontalInset * 2 : 0
    x: root.horizontalInset
}
