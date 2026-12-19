pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs

Item {
    id: root

    required property real       notchWidth
    required property bool       onFocusedMonitor

    readonly property list<Item> blurMaskItems: []
    readonly property bool       isHovered: root.visible && (hoverHandler.hovered || dropArea.containsDrag)
    readonly property real       parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real       parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real       parentTopInset: parent?.topInset ?? 0 // qmllint disable missing-property
    readonly property real       triggerHeight: 6
    readonly property list<Item> visibleMaskItems: []

    signal                       sensorHoveredChanged(bool hovered)

    height: Math.round(root.parentTopInset) + root.triggerHeight
    visible: Configs.bar.autoHideBar && root.onFocusedMonitor && width > 0
    width: Configs.bar.compactNotch ? Math.min(root.parentHoleWidth, Math.max(360, root.notchWidth + 48)) : root.parentHoleWidth
    x: Configs.bar.compactNotch ? Math.round(root.parentLeftInset + (root.parentHoleWidth - width) / 2) : Math.round(root.parentLeftInset)
    y: 0
    z: -1
    onIsHoveredChanged: root.sensorHoveredChanged(root.isHovered)

    HoverHandler {
        id: hoverHandler

        enabled: root.visible
    }

    DropArea {
        id: dropArea

        anchors.fill: parent
        enabled: root.visible
    }
}
