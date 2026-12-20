pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    required property rect     attachment
    required property rect     body
    required property real     filletRadius
    required property real     shadowPadding

    readonly property alias    blurMask: blurMask
    readonly property real     bodyBottom: body.y + body.height
    readonly property real     bottomFillet: bodyBottom > attachment.y && bodyBottom <= attachment.y + attachment.height ? Math.min(maximumFillet, attachment.y + attachment.height - bodyBottom) : 0
    readonly property real     maximumFillet: Math.min(filletRadius, body.width / 2, body.height / 2)
    readonly property vector4d shaderBounds: Qt.vector4d(body.x, body.y, body.width, body.height)
    readonly property vector4d shaderProfile: Qt.vector4d(topCorner, bottomCorner, topFillet, bottomFillet)
    readonly property real     topFillet: body.y >= attachment.y && body.y < attachment.y + attachment.height ? Math.min(maximumFillet, body.y - attachment.y) : 0
    readonly property alias    visibleMask: visibleMask

    property real              bottomCorner: topCorner
    property real              topCorner: 0

    height: body.height + topFillet + bottomFillet
    visible: body.width > 0 && body.height > 0
    width: body.width
    x: body.x
    y: body.y - topFillet

    Item {
        id: blurMask

        height: root.body.height
        width: root.width
        y: root.topFillet
    }

    Item {
        id: visibleMask

        height: root.height + 2 * root.shadowPadding
        width: root.width + 2 * root.shadowPadding
        x: -root.shadowPadding
        y: -root.shadowPadding
    }
}
