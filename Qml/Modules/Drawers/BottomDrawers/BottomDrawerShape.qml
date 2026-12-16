pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Utils

ShaderEffect {
    id: root

    required property real  borderOverlap
    required property color color
    required property real  cornerRadius
    required property real  dockDepth
    required property real  dockLength
    required property real  filletRadius
    required property real  panelDepth
    required property real  panelLength
    required property real  stepFilletRadius

    property color          fillColor: color
    property real           hasBottomBorderShadow: 0.0
    property vector2d       resolution: Qt.vector2d(width, height)
    property real           shadowBlur: 0.0
    property color          shadowColor: "transparent"
    property real           shadowSolidity: 0.0

    blending: true
    fragmentShader: Paths.projectRoot + "/Assets/shaders/bottomDrawerShape.frag.qsb"
    visible: dockDepth > 0 || panelDepth > 0
}
