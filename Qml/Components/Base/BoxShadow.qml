import QtQuick

import qs.Core.Utils

ShaderEffect {
    id: root

    // CSS box-shadow style API
    property real          blur: 16
    property real          boxHeight: parent ? parent.height : 100
    property real          boxWidth: parent ? parent.width : 100
    property real          offsetX: 0
    property real          offsetY: 6
    property real          radius: 0
    property color         shadowColor: Qt.rgba(0, 0, 0, 0.35)
    property real          spread: 0

    readonly property real _halfExtentX: Math.max(0, boxWidth * 0.5 + spread) + Math.max(blur, 1)
    readonly property real _halfExtentY: Math.max(0, boxHeight * 0.5 + spread) + Math.max(blur, 1)

    x: (boxWidth - width) * 0.5 + offsetX
    y: (boxHeight - height) * 0.5 + offsetY
    width: _halfExtentX * 2
    height: _halfExtentY * 2

    readonly property real cornerRadius: Math.min(radius > 0 ? Math.max(0, radius + spread) : 0, Math.min(halfBoxSize.width, halfBoxSize.height))
    readonly property size halfBoxSize: Qt.size(Math.max(0, boxWidth * 0.5 + spread), Math.max(0, boxHeight * 0.5 + spread))
    readonly property size itemSize: Qt.size(width, height)

    z: -1
    blending: true
    fragmentShader: `${Paths.projectRoot}/Assets/shaders/boxshadow.frag.qsb`
}
