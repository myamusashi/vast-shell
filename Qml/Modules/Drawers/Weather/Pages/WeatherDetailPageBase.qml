pragma ComponentBehavior: Bound

import QtQuick
import M3Shapes
import Vast.Color

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services.Theme

Item {
    id: root

    required property Component content

    readonly property real      clampedProgress: Math.max(0, Math.min(1, openProgress))
    readonly property real      floatArc: Math.sin(clampedProgress * Math.PI)
    readonly property bool      needsShapeMorph: zoomOriginShape !== MaterialShape.Square
    readonly property real      originCornerRadius: Math.min(zoomOriginRadius, Math.min(zoomOriginWidth, zoomOriginHeight) * 0.5)
    readonly property color     surfaceColor: ColorUtils.blendColors(ColorsService.m3Colors.m3SurfaceContainer, GlobalStates.drawerColors, clampedProgress)

    property bool               isOpen: false
    property real               openProgress: 0.0
    property bool               readyToAnimate: false
    property real               zoomOriginHeight: 150
    property real               zoomOriginRadius: 45
    property int                zoomOriginShape: MaterialShape.Square
    property real               zoomOriginWidth: 150
    property real               zoomOriginX: parent ? (parent.width - zoomOriginWidth) * 0.5 : 0
    property real               zoomOriginY: parent ? (parent.height - zoomOriginHeight) * 0.5 : 0

    function                    syncMorphShape(): void {
        if (!needsShapeMorph)
            return;
        morphShape.beginBatchUpdate();
        morphShape.fromShape     = zoomOriginShape;
        morphShape.toShape       = MaterialShape.Square;
        morphShape.morphProgress = surfaceHost.morphRatio;
        morphShape.endBatchUpdate();
    }

    anchors.fill: parent
    visible: isOpen || clampedProgress > 0.001
    Component.onCompleted: syncMorphShape()
    onClampedProgressChanged: {
        if (needsShapeMorph)
            morphShape.morphProgress = surfaceHost.morphRatio;
    }
    onIsOpenChanged: {
        openAnim.stop();
        closeAnim.stop();
        if (!readyToAnimate) {
            openProgress = isOpen ? 1.0 : 0.0;
            return;
        }
        if (isOpen)
            openAnim.restart();
        else
            closeAnim.restart();
    }
    onZoomOriginShapeChanged: syncMorphShape()

    NumberAnimation {
        id: openAnim

        duration: Appearance.animations.durations.emphasized
        easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
        easing.type: Easing.BezierSpline
        property: "openProgress"
        target: root
        to: 1.0
    }

    NumberAnimation {
        id: closeAnim

        duration: Appearance.animations.durations.emphasizedDecel
        easing.bezierCurve: Appearance.animations.curves.emphasized
        easing.type: Easing.BezierSpline
        property: "openProgress"
        target: root
        to: 0.0
    }

    Rectangle {
        id: scrim

        anchors.fill: parent
        color: ColorsService.m3Colors.m3Scrim
        opacity: 0.22 * root.clampedProgress
        visible: opacity > 0.001
    }

    Item {
        id: surfaceHost

        readonly property real containerOpacity: Math.min(1.0, root.clampedProgress / 0.14)
        readonly property real inverseProgress: 1.0 - root.clampedProgress
        readonly property real morphRatio: Math.min(1.0, root.clampedProgress / 0.48)
        readonly property real pageBlend: root.needsShapeMorph ? Math.max(0.0, Math.min(1.0, (root.clampedProgress - 0.34) / 0.24)) : 1.0
        readonly property real pageCornerRadius: root.needsShapeMorph ? (Math.min(width, height) * 0.30 * Math.max(0.0, 1.0 - Math.max(0.0, root.clampedProgress - 0.34) / 0.66)) : (root.originCornerRadius * inverseProgress)
        readonly property real shadowRadius: root.originCornerRadius * inverseProgress
        readonly property real targetHeight: Math.max(1, root.zoomOriginHeight)
        readonly property real targetWidth: Math.max(1, root.zoomOriginWidth)

        height: targetHeight + (root.height - targetHeight) * root.clampedProgress
        opacity: containerOpacity
        scale: 1.0 + 0.022 * root.floatArc
        transformOrigin: Item.Center
        width: targetWidth + (root.width - targetWidth) * root.clampedProgress
        x: root.zoomOriginX * inverseProgress
        y: root.zoomOriginY * inverseProgress - 6 * root.floatArc

        Elevation {
            anchors.fill: parent
            level: 4
            opacity: root.floatArc
            radius: surfaceHost.shadowRadius
            visible: root.floatArc > 0.01
        }

        Item {
            id: morphShapeHost

            height: surfaceHost.targetHeight
            opacity: root.needsShapeMorph && surfaceHost.pageBlend < 0.99 ? 1.0 : 0.0
            visible: root.needsShapeMorph
            width: surfaceHost.targetWidth
            x: 0
            y: 0
            transform: Scale {
                origin.x: 0
                origin.y: 0
                xScale: surfaceHost.width / surfaceHost.targetWidth
                yScale: surfaceHost.height / surfaceHost.targetHeight
            }

            MaterialShape {
                id: morphShape

                anchors.fill: parent
                animationDuration: 0
                color: root.surfaceColor
                fromShape: MaterialShape.Circle
                morphProgress: 0.0
                toShape: MaterialShape.Square
            }
        }

        Rectangle {
            id: pageSurface

            anchors.fill: parent
            clip: true
            color: root.surfaceColor
            opacity: surfaceHost.pageBlend
            radius: surfaceHost.pageCornerRadius
            visible: opacity > 0.001

            Item {
                id: contentHost

                readonly property real closedScale: Math.max(0.78, Math.min(1.0, root.zoomOriginWidth / Math.max(1, root.width)))

                height: Math.max(1, root.height - Appearance.margin.normal * 2)
                opacity: root.isOpen ? Math.max(0.0, Math.min(1.0, (root.clampedProgress - 0.32) / 0.50)) : Math.max(0.0, Math.min(1.0, (root.clampedProgress - 0.50) / 0.42))
                scale: closedScale + (1.0 - closedScale) * root.clampedProgress
                transformOrigin: Item.Top
                width: Math.max(1, root.width - Appearance.margin.normal * 2)
                x: (pageSurface.width - width) * 0.5
                y: Appearance.margin.normal

                Loader {
                    active: root.visible
                    asynchronous: true
                    sourceComponent: root.content

                    anchors {
                        fill: parent
                        leftMargin: Appearance.margin.small
                        rightMargin: Appearance.margin.small
                    }
                }
            }
        }
    }
}
