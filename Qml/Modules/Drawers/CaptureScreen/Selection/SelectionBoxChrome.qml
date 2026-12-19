pragma ComponentBehavior: Bound

import QtQuick
import Vast.Capture

import qs.Services.Theme

Item {
    id: root

    required property int  activeHandle
    required property bool clipBottom
    required property bool clipLeft
    required property bool clipRight
    required property bool clipTop
    required property int  hoveredHandle
    required property bool isActiveDrag
    required property rect localRect

    readonly property int  cornerHandleSize: 10
    readonly property int  edgeHandleLength: 22
    readonly property int  edgeHandleThickness: 5
    readonly property bool showEdgeHandles: localRect.width >= 48 && localRect.height >= 48

    function               isHandleHighlighted(handle: int): bool {
        return root.activeHandle === handle || root.hoveredHandle === handle;
    }

    height: localRect.height
    width: localRect.width
    x: localRect.x
    y: localRect.y

    // High-contrast outer hairline so border stays legible on both bright and dark content
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        border.color: Qt.alpha(ColorsService.m3Colors.m3Scrim, 0.55)
        border.width: 1
        color: "transparent"
    }

    // Primary selection border
    Rectangle {
        anchors.fill: parent
        border.color: ColorsService.m3Colors.m3Primary
        border.width: 2
        color: "transparent"
    }

    // Subtle rule-of-thirds guides while actively dragging or resizing
    Item {
        anchors.fill: parent
        visible: root.isActiveDrag && root.width >= 60 && root.height >= 60

        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.32)
            height: parent.height
            width: 1
            x: Math.round(parent.width / 3)
        }

        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.32)
            height: parent.height
            width: 1
            x: Math.round((parent.width * 2) / 3)
        }

        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.32)
            height: 1
            width: parent.width
            y: Math.round(parent.height / 3)
        }

        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.32)
            height: 1
            width: parent.width
            y: Math.round((parent.height * 2) / 3)
        }
    }

    // 4 corner handles
    CornerHandle {
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.TopLeft)
        visible: !root.clipLeft && !root.clipTop
        x: -width / 2
        y: -height / 2
    }

    CornerHandle {
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.TopRight)
        visible: !root.clipRight && !root.clipTop
        x: root.width - width / 2
        y: -height / 2
    }

    CornerHandle {
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.BottomLeft)
        visible: !root.clipLeft && !root.clipBottom
        x: -width / 2
        y: root.height - height / 2
    }

    CornerHandle {
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.BottomRight)
        visible: !root.clipRight && !root.clipBottom
        x: root.width - width / 2
        y: root.height - height / 2
    }

    // 4 edge pill handles
    EdgeHandle {
        height: root.edgeHandleThickness
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.Top)
        visible: root.showEdgeHandles && !root.clipTop
        width: Math.min(root.edgeHandleLength, Math.max(10, root.width * 0.35))
        x: (root.width - width) / 2
        y: -height / 2
    }

    EdgeHandle {
        height: root.edgeHandleThickness
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.Bottom)
        visible: root.showEdgeHandles && !root.clipBottom
        width: Math.min(root.edgeHandleLength, Math.max(10, root.width * 0.35))
        x: (root.width - width) / 2
        y: root.height - height / 2
    }

    EdgeHandle {
        height: Math.min(root.edgeHandleLength, Math.max(10, root.height * 0.35))
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.Left)
        visible: root.showEdgeHandles && !root.clipLeft
        width: root.edgeHandleThickness
        x: -width / 2
        y: (root.height - height) / 2
    }

    EdgeHandle {
        height: Math.min(root.edgeHandleLength, Math.max(10, root.height * 0.35))
        highlighted: root.isHandleHighlighted(RegionSelectionController.EResizeHandle.Right)
        visible: root.showEdgeHandles && !root.clipRight
        width: root.edgeHandleThickness
        x: root.width - width / 2
        y: (root.height - height) / 2
    }

    component CornerHandle: Rectangle {
        required property bool highlighted

        border.color: highlighted ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3Primary
        border.width: 2
        color: highlighted ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Surface
        height: highlighted ? root.cornerHandleSize + 2 : root.cornerHandleSize
        radius: width / 2
        width: highlighted ? root.cornerHandleSize + 2 : root.cornerHandleSize
    }
    component EdgeHandle: Rectangle {
        required property bool highlighted

        border.color: highlighted ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3Primary
        border.width: 1
        color: highlighted ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Surface
        radius: Math.min(width, height) / 2
    }
}
