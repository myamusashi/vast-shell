pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Core.Utils

WrapperItem {
    id: root

    property alias color: cornerEffect.fillColor
    property int   corner
    property real  radius: 20

    Component.onCompleted: {
        switch (corner) {
        case 0:
            anchors.left = parent.left;
            anchors.top = parent.top;
            break;
        case 1:
            anchors.top = parent.top;
            anchors.right = parent.right;
            break;
        case 2:
            anchors.right = parent.right;
            anchors.bottom = parent.bottom;
            break;
        case 3:
            anchors.left = parent.left;
            anchors.bottom = parent.bottom;
            break;
        }
    }

    ShaderEffect {
        id: cornerEffect

        property real     corner: root.corner
        property vector4d cutoutsHorizontal0: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d cutoutsHorizontal1: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d cutoutsVertical0: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d cutoutsVertical1: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property real     edgeHorizontal: 0
        property real     edgeVertical: 0
        property color    fillColor: "transparent"
        property vector2d origin: Qt.vector2d(0, 0)
        property real     radius: root.radius
        property vector2d resolution: Qt.vector2d(width, height)
        property real     shadowBlur: 0
        property color    shadowColor: "transparent"
        property real     shadowSolidity: 0

        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/cornerFillet.frag.qsb"
        implicitHeight: Math.ceil(root.radius)
        implicitWidth: Math.ceil(root.radius)
    }
}
