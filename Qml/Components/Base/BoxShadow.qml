import QtQuick

import qs.Core.Utils

ShaderEffect {
    id: root

    // CSS box-shadow style API
    readonly property real cornerRadius: Math.min(radius > 0 ? Math.max(0, radius + spread) : 0, Math.min(halfBoxSize.width, halfBoxSize.height))
    readonly property int  guardPadding: 2
    readonly property size halfBoxSize: Qt.size(Math.max(0, boxWidth * 0.5 + spread), Math.max(0, boxHeight * 0.5 + spread))
    readonly property size itemSize: Qt.size(width, height)
    readonly property int  pad: Math.ceil(Math.max(0, spread) + Math.max(blur, 1)) + guardPadding

    property real          blur: 16
    property real          boxHeight: parent ? parent.height : 100
    property real          boxWidth: parent ? parent.width : 100
    property real          offsetX: 0
    property real          offsetY: 6
    property real          radius: 0
    property color         shadowColor: Qt.rgba(0, 0, 0, 0.35)
    property real          spread: 0

    x: Math.round(offsetX) - pad
    y: Math.round(offsetY) - pad
    width: Math.ceil(boxWidth) + pad * 2
    height: Math.ceil(boxHeight) + pad * 2
    z: -1
    blending: true
    fragmentShader: `${Paths.projectRoot}/Assets/shaders/boxshadow.frag.qsb`
}
