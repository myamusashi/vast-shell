pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.States
import qs.Modules.Drawers.Bar.Notch

Item {
    id: root

    required property ScreenBorder border
    required property real         filletRadius
    required property rect         panelBounds
    required property rect         railBounds

    readonly property real         attachedFillet: Math.min(filletRadius, railBounds.width / 2)
    readonly property var          borderShadowCutouts: visible ? [
        {
            edge: Qt.LeftEdge,
            start: Math.floor(railBounds.top - attachedFillet),
            end: Math.ceil(railBounds.bottom + attachedFillet)
        }
    ] : []
    readonly property bool         hasPanel: visible && panelBounds.width > 0 && panelBounds.height > 0
    readonly property real         shadowExtent: border.shadowColor.a > 0 ? border.shadowBlur : 0
    readonly property real         shadowPadding: shadowExtent > 0 ? Math.ceil(shadowExtent) + 2 : 0
    readonly property real         stepRadius: Appearance.rounding.normal
    readonly property list<Item>   visibleMaskItems: [railVisibleMask, panelVisibleMask]

    visible: railBounds.width > 0 && railBounds.height > 0

    Item {
        id: railVisibleMask

        height: Math.ceil(root.railBounds.bottom + root.attachedFillet) + root.shadowPadding - y
        width: root.railBounds.width + root.shadowPadding
        x: root.railBounds.left
        y: Math.floor(root.railBounds.top - root.attachedFillet) - root.shadowPadding
    }

    Item {
        id: panelVisibleMask

        readonly property real seamPadding: Math.min(root.railBounds.width, root.stepRadius + root.shadowPadding)

        height: root.panelBounds.height + 2 * (root.stepRadius + root.shadowPadding)
        visible: root.hasPanel
        width: root.panelBounds.width + seamPadding + root.shadowPadding
        x: root.panelBounds.left - seamPadding
        y: root.panelBounds.top - root.stepRadius - root.shadowPadding
    }

    TopNotchShape {
        // Rotate the shader so depth grows rightward and its horizontal axis runs upward.
        barDepth: root.railBounds.width
        barLeft: y - root.railBounds.bottom
        barRight: y - root.railBounds.top
        borderOverlap: 1
        color: GlobalStates.drawerColors
        cornerRadius: Appearance.rounding.normal
        filletRadius: root.attachedFillet
        hasTopBorderShadow: root.railBounds.left > 0 ? 1 : 0
        height: root.railBounds.width + panelDepth + root.shadowPadding
        panelDepth: root.hasPanel ? root.panelBounds.width : 0
        panelLeft: y - root.panelBounds.bottom
        panelRight: y - root.panelBounds.top
        rotation: -90
        shadowBlur: root.shadowExtent
        shadowColor: root.border.shadowColor
        shadowSolidity: root.border.shadowSolidity
        stepFilletRadius: root.stepRadius
        transformOrigin: Item.TopLeft
        width: y - (root.hasPanel ? Math.min(railVisibleMask.y, panelVisibleMask.y) : railVisibleMask.y)
        x: root.railBounds.left
        y: root.hasPanel ? Math.max(railVisibleMask.y + railVisibleMask.height, panelVisibleMask.y + panelVisibleMask.height) : railVisibleMask.y + railVisibleMask.height
    }
}
