import QtQuick

import qs.Services.Theme

Item {
    id: root

    readonly property real cornerExpansion: inset ? 0 : (outerOffset + thickness)

    property bool          active: false
    property real          bottomLeftRadius: -1
    property real          bottomRightRadius: -1
    property color         focusColor: ColorsService.m3Colors.m3Secondary
    property bool          inset: false
    property real          outerOffset: 2
    property real          radius: 0
    property real          thickness: 3
    property real          topLeftRadius: -1
    property real          topRightRadius: -1

    function               resolveCorner(overrideRadius: real, maxCorner: real): real {
        const base = overrideRadius >= 0 ? overrideRadius : radius;
        if (base >= 500)
            return maxCorner;
        return Math.min(maxCorner, Math.max(0, base + cornerExpansion));
    }

    anchors.fill: parent
    visible: ringRect.opacity > 0.001

    Rectangle {
        id: ringRect

        readonly property real maxCorner: Math.min(width, height) * 0.5

        anchors.fill: parent
        anchors.margins: root.inset ? 0 : -(root.outerOffset + root.thickness)
        border.color: root.focusColor
        border.width: root.thickness
        bottomLeftRadius: root.resolveCorner(root.bottomLeftRadius, maxCorner)
        bottomRightRadius: root.resolveCorner(root.bottomRightRadius, maxCorner)
        color: "transparent"
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.96
        topLeftRadius: root.resolveCorner(root.topLeftRadius, maxCorner)
        topRightRadius: root.resolveCorner(root.topRightRadius, maxCorner)
        Behavior on border.color {
            CAnim {
                speed: CAnim.Fast
            }
        }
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
    }
}
