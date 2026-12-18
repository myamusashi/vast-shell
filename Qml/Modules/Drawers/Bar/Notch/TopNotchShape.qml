pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Utils

ShaderEffect {
    id: root

    required property real  barDepth
    required property real  barLeft
    required property real  barRight
    required property real  borderOverlap
    required property color color
    required property real  cornerRadius
    required property real  filletRadius
    required property real  panelDepth
    required property real  panelLeft
    required property real  panelRight
    required property real  stepFilletRadius

    property color          fillColor: color
    property real           hasTopBorderShadow: 0.0
    property vector2d       resolution: Qt.vector2d(width, height)
    property real           shadowBlur: 0.0
    property color          shadowColor: "transparent"
    property real           shadowSolidity: 0.0

    blending: true
    fragmentShader: Paths.projectRoot + "/Assets/shaders/topNotchShape.frag.qsb"
    visible: barDepth > 0 || panelDepth > 0
}
