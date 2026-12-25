import QtQuick

import qs.Services.Theme

// credit: https://github.com/caelestia-dots/shell/blob/main/components/effects/Elevation.qml
Item {
    id: root

    readonly property alias shadowItem: shadow

    property alias          blur: shadow.blur
    property alias          color: shadow.shadowColor
    property real           elevationDp: [0, 1, 3, 6, 8, 12][level]
    property int            level
    property alias          offsetX: shadow.offsetX
    property alias          offsetY: shadow.offsetY
    property alias          radius: shadow.radius
    property alias          spread: shadow.spread

    anchors.fill: parent
    z: -1
    Behavior on elevationDp {
        EffectsAnim {
            speed: EffectsAnim.Default
        }
    }

    BoxShadow {
        id: shadow

        blur: (root.elevationDp * 5) ** 0.7
        boxHeight: root.height
        boxWidth: root.width
        offsetY: Math.round(root.elevationDp / 2)
        shadowColor: Qt.alpha(ColorsService.m3Colors.m3Shadow, ColorsService.isDarkMode ? 0.65 : 0.24)
        spread: -root.elevationDp * 0.3 + (root.elevationDp * 0.1) ** 2
        visible: shadowColor.a > 0 && boxWidth > 0 && boxHeight > 0 && (blur > 0 || spread > 0 || offsetX !== 0 || offsetY !== 0)
        Behavior on shadowColor {
            CAnim {
                speed: CAnim.Fast
            }
        }
    }
}
