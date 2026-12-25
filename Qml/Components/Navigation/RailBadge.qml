import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property bool hasBadge: text !== "" || dot

    property bool          dot: false
    property string        text: ""

    implicitHeight: text !== "" ? 16 : 6
    implicitWidth: text !== "" ? Math.max(16, badgeText.implicitWidth + 8) : 6
    opacity: hasBadge ? 1 : 0
    scale: hasBadge ? 1 : 0.4
    visible: opacity > 0.01
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Behavior on scale {
        SpatialAnim {
            speed: SpatialAnim.Fast
        }
    }

    StyledRect {
        anchors.fill: parent
        color: ColorsService.m3Colors.m3Error
        radius: Appearance.rounding.full

        StyledText {
            id: badgeText

            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3OnError
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.Medium
            text: root.text
            visible: root.text !== ""
        }
    }
}
