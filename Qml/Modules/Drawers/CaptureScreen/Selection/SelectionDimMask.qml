pragma ComponentBehavior: Bound

import QtQuick

import qs.Services.Theme

Item {
    id: root

    required property bool  hasSelection
    required property rect  localRect

    readonly property color dimColor: Qt.alpha(ColorsService.m3Colors.m3Scrim, 0.52)
    readonly property real  selBottom: localRect.y + localRect.height
    readonly property real  selRight: localRect.x + localRect.width

    Rectangle {
        anchors.fill: parent
        color: root.dimColor
        visible: !root.hasSelection
    }

    // Top strip
    Rectangle {
        color: root.dimColor
        height: Math.max(0, root.localRect.y)
        visible: root.hasSelection && height > 0
        width: root.width
        x: 0
        y: 0
    }

    // Bottom strip
    Rectangle {
        color: root.dimColor
        height: Math.max(0, root.height - root.selBottom)
        visible: root.hasSelection && height > 0
        width: root.width
        x: 0
        y: root.selBottom
    }

    // Left strip
    Rectangle {
        color: root.dimColor
        height: root.localRect.height
        visible: root.hasSelection && width > 0 && height > 0
        width: Math.max(0, root.localRect.x)
        x: 0
        y: root.localRect.y
    }

    // Right strip
    Rectangle {
        color: root.dimColor
        height: root.localRect.height
        visible: root.hasSelection && width > 0 && height > 0
        width: Math.max(0, root.width - root.selRight)
        x: root.selRight
        y: root.localRect.y
    }
}
