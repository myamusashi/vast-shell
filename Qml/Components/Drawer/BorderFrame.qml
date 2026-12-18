pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    required property color       color
    required property bool        isFocusedMonitor
    required property ShellScreen window
    required property bool        isDockVisible

    readonly property real        borderSize: enableOuterBorder ? outerBorderSize : 0
    readonly property vector4d    bottomCutouts0: packCutouts(bottomCutouts, 0)
    readonly property vector4d    bottomCutouts1: packCutouts(bottomCutouts, 2)
    readonly property real        bottomShadowStrength: shadowExtent > 0 ? Math.min(1, snappedBottomThickness / shadowExtent) : 0
    readonly property real        cornerExtent: Math.floor(Math.min(Math.max(effectiveInnerRadius, shadowQuadExtent), holeWidth / 2, holeHeight / 2))
    readonly property real        effectiveInnerRadius: Math.floor(Math.max(0, Math.min(innerRadius, holeWidth / 2, holeHeight / 2)))
    readonly property real        holeBottom: height - snappedBottomThickness
    readonly property real        holeHeight: Math.max(0, height - snappedTopThickness - snappedBottomThickness)
    readonly property real        holeLeft: snappedLeftThickness
    readonly property real        holeRight: width - snappedRightThickness
    readonly property real        holeTop: snappedTopThickness
    readonly property real        holeWidth: Math.max(0, width - snappedLeftThickness - snappedRightThickness)
    readonly property vector4d    leftCutouts0: packCutouts(leftCutouts, 0)
    readonly property vector4d    leftCutouts1: packCutouts(leftCutouts, 2)
    readonly property real        leftShadowStrength: shadowExtent > 0 ? Math.min(1, snappedLeftThickness / shadowExtent) : 0
    readonly property vector4d    rightCutouts0: packCutouts(rightCutouts, 0)
    readonly property vector4d    rightCutouts1: packCutouts(rightCutouts, 2)
    readonly property real        rightShadowStrength: shadowExtent > 0 ? Math.min(1, snappedRightThickness / shadowExtent) : 0
    readonly property real        shadowExtent: (shadowBlur > 0 && shadowColor.a > 0) ? shadowBlur : 0
    readonly property real        shadowGuardPadding: 2
    readonly property list<Item>  shadowMaskItems: [topShadow, bottomShadow, leftShadow, rightShadow, topLeftCorner, topRightCorner, bottomRightCorner, bottomLeftCorner]
    readonly property real        shadowQuadExtent: shadowExtent > 0 ? Math.ceil(shadowExtent) + shadowGuardPadding : 0
    readonly property real        snappedBottomThickness: Math.max(0, Math.round(bottomThickness))
    readonly property real        snappedLeftThickness: Math.max(0, Math.round(leftThickness))
    readonly property real        snappedRightThickness: Math.max(0, Math.round(rightThickness))
    readonly property real        snappedTopThickness: Math.max(0, Math.round(topThickness))
    readonly property vector4d    topCutouts0: packCutouts(topCutouts, 0)
    readonly property vector4d    topCutouts1: packCutouts(topCutouts, 2)
    readonly property real        topShadowStrength: shadowExtent > 0 ? Math.min(1, snappedTopThickness / shadowExtent) : 0

    property real                 barHeight: 30
    property var                  bottomCutouts: []
    property real                 bottomThickness: exclusiveBottom.zone
    property real                 dockHeight: 0
    property bool                 enableOuterBorder: false
    property real                 innerRadius: 24
    property bool                 isAutoHideBar: false
    property bool                 isBarOpen: false
    property bool                 isCompactNotch: false
    property var                  leftCutouts: []
    property real                 leftThickness: exclusiveLeft.zone
    property real                 outerBorderSize: 0
    property var                  rightCutouts: []
    property real                 rightThickness: exclusiveRight.zone
    property real                 shadowBlur: Configs.generals.screenBorderShadow.enabled ? Math.max(0, Configs.generals.screenBorderShadow.blur) : 0
    property color                shadowColor: Qt.alpha(ColorsService.m3Colors.m3Shadow, Configs.generals.screenBorderShadow.enabled ? Math.max(0, Math.min(1, Configs.generals.screenBorderShadow.opacity)) : 0)
    property real                 shadowSolidity: Math.max(0, Math.min(1, Configs.generals.screenBorderShadow.solidity))
    property var                  topCutouts: []
    property real                 topThickness: {
        if (root.isCompactNotch)
            return root.borderSize;
        if (root.isAutoHideBar)
            return root.isBarOpen && root.isFocusedMonitor ? (root.borderSize + root.barHeight) : root.borderSize;
        return exclusiveTop.zone;
    }

    function                      packCutouts(list: var, offset: int): vector4d {
        const first  = list && list.length > offset ? list[offset] : null;
        const second = list && list.length > offset + 1 ? list[offset + 1] : null;
        return Qt.vector4d(first ? first.start : 1e6, first ? first.end : -1e6, second ? second.start : 1e6, second ? second.end : -1e6);
    }

    anchors.fill: parent
    Behavior on topThickness {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Scope {

        Exclusion {
            id: exclusiveLeft

            property alias zone: exclusiveLeft.exclusiveZone

            anchors.left: true
            exclusiveZone: Math.round(root.borderSize)
            name: "left"
        }

        Exclusion {
            id: exclusiveTop

            property alias zone: exclusiveTop.exclusiveZone

            anchors.top: true
            exclusiveZone: {
                if (root.isAutoHideBar)
                    return Math.round(root.borderSize);
                if (root.isCompactNotch)
                    return Math.round(root.isBarOpen && root.isFocusedMonitor ? (root.borderSize + root.barHeight) : root.borderSize);
                return Math.round(!root.isBarOpen ? root.outerBorderSize : (root.isFocusedMonitor ? root.outerBorderSize + root.barHeight : root.borderSize));
            }
            name: "top"
        }

        Exclusion {
            id: exclusiveRight

            property alias zone: exclusiveRight.exclusiveZone

            anchors.right: true
            exclusiveZone: Math.round(root.borderSize)
            name: "right"
        }

        Exclusion {
            id: exclusiveBottom

            property alias zone: exclusiveBottom.exclusiveZone

            anchors.bottom: true
            exclusiveZone: Math.round(root.borderSize)
            name: "bottom"
        }

        Exclusion {
            id: exclusiveDock

            property alias zone: exclusiveDock.exclusiveZone

            anchors.bottom: true
            exclusiveZone: root.isDockVisible ? Math.round(root.dockHeight) : 0
            name: "dock"
        }
    }

    Rectangle {
        id: topBar

        antialiasing: false
        color: root.color
        height: root.snappedTopThickness
        visible: height > 0 && width > 0
        width: root.holeWidth
        x: root.snappedLeftThickness
        y: 0
    }

    Rectangle {
        id: bottomBar

        antialiasing: false
        color: root.color
        height: root.snappedBottomThickness
        visible: height > 0 && width > 0
        width: root.holeWidth
        x: root.snappedLeftThickness
        y: root.height - height
    }

    Rectangle {
        id: leftBar

        antialiasing: false
        color: root.color
        height: root.height
        visible: height > 0 && width > 0
        width: root.snappedLeftThickness
        x: 0
        y: 0
    }

    Rectangle {
        id: rightBar

        antialiasing: false
        color: root.color
        height: root.height
        visible: height > 0 && width > 0
        width: root.snappedRightThickness
        x: root.width - width
        y: 0
    }

    EdgeShadow {
        id: topShadow

        cutouts0: root.topCutouts0
        cutouts1: root.topCutouts1
        edgeExtent: height
        edgeMode: 0
        height: Math.floor(Math.min(root.shadowQuadExtent, root.holeHeight))
        opacity: root.topShadowStrength
        spanLength: width
        spanStart: x
        width: Math.max(0, root.holeWidth - root.cornerExtent * 2)
        x: root.holeLeft + root.cornerExtent
        y: root.holeTop
    }

    EdgeShadow {
        id: bottomShadow

        cutouts0: root.bottomCutouts0
        cutouts1: root.bottomCutouts1
        edgeExtent: height
        edgeMode: 1
        height: Math.floor(Math.min(root.shadowQuadExtent, root.holeHeight))
        opacity: root.bottomShadowStrength
        spanLength: width
        spanStart: x
        width: Math.max(0, root.holeWidth - root.cornerExtent * 2)
        x: root.holeLeft + root.cornerExtent
        y: root.holeBottom - height
    }

    EdgeShadow {
        id: leftShadow

        cutouts0: root.leftCutouts0
        cutouts1: root.leftCutouts1
        edgeExtent: width
        edgeMode: 2
        height: Math.max(0, root.holeHeight - root.cornerExtent * 2)
        opacity: root.leftShadowStrength
        spanLength: height
        spanStart: y
        width: Math.floor(Math.min(root.shadowQuadExtent, root.holeWidth))
        x: root.holeLeft
        y: root.holeTop + root.cornerExtent
    }

    EdgeShadow {
        id: rightShadow

        cutouts0: root.rightCutouts0
        cutouts1: root.rightCutouts1
        edgeExtent: width
        edgeMode: 3
        height: Math.max(0, root.holeHeight - root.cornerExtent * 2)
        opacity: root.rightShadowStrength
        spanLength: height
        spanStart: y
        width: Math.floor(Math.min(root.shadowQuadExtent, root.holeWidth))
        x: root.holeRight - width
        y: root.holeTop + root.cornerExtent
    }

    CornerFillet {
        id: topLeftCorner

        cornerIndex: 0
        cutoutsHorizontal0: root.topCutouts0
        cutoutsHorizontal1: root.topCutouts1
        cutoutsVertical0: root.leftCutouts0
        cutoutsVertical1: root.leftCutouts1
        edgeHorizontal: root.topShadowStrength
        edgeVertical: root.leftShadowStrength
        x: root.holeLeft
        y: root.holeTop
    }

    CornerFillet {
        id: topRightCorner

        cornerIndex: 1
        cutoutsHorizontal0: root.topCutouts0
        cutoutsHorizontal1: root.topCutouts1
        cutoutsVertical0: root.rightCutouts0
        cutoutsVertical1: root.rightCutouts1
        edgeHorizontal: root.topShadowStrength
        edgeVertical: root.rightShadowStrength
        x: root.holeRight - width
        y: root.holeTop
    }

    CornerFillet {
        id: bottomRightCorner

        cornerIndex: 2
        cutoutsHorizontal0: root.bottomCutouts0
        cutoutsHorizontal1: root.bottomCutouts1
        cutoutsVertical0: root.rightCutouts0
        cutoutsVertical1: root.rightCutouts1
        edgeHorizontal: root.bottomShadowStrength
        edgeVertical: root.rightShadowStrength
        x: root.holeRight - width
        y: root.holeBottom - height
    }

    CornerFillet {
        id: bottomLeftCorner

        cornerIndex: 3
        cutoutsHorizontal0: root.bottomCutouts0
        cutoutsHorizontal1: root.bottomCutouts1
        cutoutsVertical0: root.leftCutouts0
        cutoutsVertical1: root.leftCutouts1
        edgeHorizontal: root.bottomShadowStrength
        edgeVertical: root.leftShadowStrength
        x: root.holeLeft
        y: root.holeBottom - height
    }

    component CornerFillet: ShaderEffect {
        required property int cornerIndex

        property real         corner: cornerIndex
        property vector4d     cutoutsHorizontal0: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d     cutoutsHorizontal1: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d     cutoutsVertical0: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d     cutoutsVertical1: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property real         edgeHorizontal: 0
        property real         edgeVertical: 0
        property color        fillColor: root.color
        property vector2d     origin: Qt.vector2d(x, y)
        property real         radius: root.effectiveInnerRadius
        property vector2d     resolution: Qt.vector2d(width, height)
        property real         shadowBlur: root.shadowExtent
        property color        shadowColor: root.shadowColor
        property real         shadowSolidity: root.shadowSolidity

        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/cornerFillet.frag.qsb"
        height: root.cornerExtent
        visible: root.cornerExtent > 0 && ((root.effectiveInnerRadius > 0 && root.color.a > 0) || (root.shadowExtent > 0 && (edgeHorizontal > 0 || edgeVertical > 0)))
        width: root.cornerExtent
    }
    component EdgeShadow: ShaderEffect {
        required property real edgeMode

        property vector4d      cutouts0: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property vector4d      cutouts1: Qt.vector4d(1e6, -1e6, 1e6, -1e6)
        property real          edgeExtent: 0
        property real          shadowBlur: root.shadowExtent
        property color         shadowColor: root.shadowColor
        property real          shadowSolidity: root.shadowSolidity
        property real          spanLength: 0
        property real          spanStart: 0

        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/edgeShadow.frag.qsb"
        visible: opacity > 0 && width > 0 && height > 0 && root.shadowExtent > 0
    }
    component Exclusion: PanelWindow { // qmllint disable
        property string name

        WlrLayershell.namespace: `quickshell:${name}ExclusionZone`
        implicitHeight: 0
        implicitWidth: 0
        screen: root.window
    }
}
