pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property bool active: slot0.active || slot1.active

    property real          bottomLeftRadius: -1
    property real          bottomRightRadius: -1
    property int           cancelDuration: 150
    property color         color: ColorsService.m3Colors.m3OnSurface
    property int           expandDuration: Appearance.animations.durations.expressiveDefaultSpatial
    property int           fadeInDuration: 75
    property int           fadeOutDuration: 280
    property color         glitterColor: color
    property real          glitterOpacity: 0.30
    property real          glitterStrength: 0.45
    property int           nextSlot: 0
    property real          radius: 0
    property real          rippleOpacity: 0.12
    property real          shaderTime: 0
    property real          topLeftRadius: -1
    property real          topRightRadius: -1

    function               burst(originX: real, originY: real): void {
        press(originX, originY);
        release();
    }

    function               cancel(): void {
        slot0.cancel();
        slot1.cancel();
    }

    function               press(originX: real, originY: real): void {
        if (!visible || width <= 0 || height <= 0)
            return;

        const clampedX = Math.max(0, Math.min(width, originX));
        const clampedY = Math.max(0, Math.min(height, originY));
        const slot     = nextSlot === 0 ? slot0 : slot1;
        nextSlot       = nextSlot === 0 ? 1 : 0;
        slot.press(clampedX, clampedY);
    }

    function               release(): void {
        slot0.release();
        slot1.release();
    }

    function               reset(): void {
        slot0.reset();
        slot1.reset();
        shaderTime = 0;
    }

    onVisibleChanged: {
        if (!visible)
            reset();
    }

    WaveSlot {
        id: slot0
    }

    WaveSlot {
        id: slot1
    }

    FrameAnimation {
        running: root.active && root.visible && root.glitterStrength > 0.001
        onTriggered: root.shaderTime = (root.shaderTime + frameTime) % 60.0
    }

    ShaderEffect {
        readonly property vector4d cornerRadii: Qt.vector4d(Math.max(0, Math.min(root.topLeftRadius >= 0 ? root.topLeftRadius : root.radius, maxCorner)), Math.max(0, Math.min(root.topRightRadius >= 0 ? root.topRightRadius : root.radius, maxCorner)), Math.max(0, Math.min(root.bottomRightRadius >= 0 ? root.bottomRightRadius : root.radius, maxCorner)), Math.max(0, Math.min(root.bottomLeftRadius >= 0 ? root.bottomLeftRadius : root.radius, maxCorner)))
        readonly property color    glitterColor: Qt.alpha(root.glitterColor, root.glitterColor.a * root.glitterOpacity)
        readonly property real     glitterStrength: root.glitterStrength
        readonly property size     itemSize: Qt.size(width, height)
        readonly property real     maxCorner: Math.min(width, height) * 0.5
        readonly property color    rippleColor: Qt.alpha(root.color, root.color.a * root.rippleOpacity)
        readonly property real     time: root.shaderTime
        readonly property vector4d wave0: slot0.packed
        readonly property vector4d wave1: slot1.packed

        anchors.fill: parent
        blending: true
        fragmentShader: `${Paths.projectRoot}/Assets/shaders/ripple.frag.qsb`
        visible: root.active && width > 0 && height > 0
    }

    component WaveSlot: QtObject {
        id: slot

        readonly property bool       active: alpha > 0.001 || expandAnimation.running || fadeInAnimation.running || fadeOutAnimation.running
        readonly property vector4d   packed: Qt.vector4d(originX, originY, progress, alpha)

        property real                alpha: 0
        property NumberAnimation     expandAnimation: NumberAnimation {
            duration: root.expandDuration
            easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
            easing.type: Easing.BezierSpline
            from: 0
            property: "progress"
            target: slot
            to: 1
        }
        property NumberAnimation     fadeInAnimation: NumberAnimation {
            duration: root.fadeInDuration
            easing.type: Easing.OutQuad
            property: "alpha"
            target: slot
            to: 1
        }
        property SequentialAnimation fadeOutAnimation: SequentialAnimation {

            NumberAnimation {
                id: finishFadeIn

                duration: 0
                easing.type: Easing.OutQuad
                property: "alpha"
                target: slot
                to: 1
            }

            PauseAnimation {
                id: releaseHold

                duration: 0
            }

            NumberAnimation {
                id: releaseFade

                duration: root.fadeOutDuration
                easing.bezierCurve: Appearance.animations.curves.expressiveDefaultEffects
                easing.type: Easing.BezierSpline
                property: "alpha"
                target: slot
                to: 0
            }
        }
        property bool                held: false
        property real                originX: 0
        property real                originY: 0
        property real                progress: 0

        function                     cancel(): void {
            if (!held)
                return;
            held = false;
            fadeInAnimation.stop();
            fadeOutAnimation.stop();
            finishFadeIn.duration = 0;
            releaseHold.duration  = 0;
            releaseFade.duration  = root.cancelDuration;
            fadeOutAnimation.restart();
        }

        function                     press(x: real, y: real): void {
            expandAnimation.stop();
            fadeInAnimation.stop();
            fadeOutAnimation.stop();
            originX  = x;
            originY  = y;
            progress = 0;
            alpha    = 0;
            held     = true;
            expandAnimation.restart();
            fadeInAnimation.restart();
        }

        function                     release(): void {
            if (!held)
                return;
            held = false;
            fadeInAnimation.stop();
            fadeOutAnimation.stop();
            const quickTap        = progress < 0.35;
            finishFadeIn.duration = alpha < 0.99 ? Math.max(15, Math.round((1 - alpha) * root.fadeInDuration)) : 0;
            releaseHold.duration  = quickTap ? 55 : 0;
            releaseFade.duration  = quickTap ? root.fadeOutDuration : Math.round(root.fadeOutDuration * 0.82);
            fadeOutAnimation.restart();
        }

        function                     reset(): void {
            held = false;
            expandAnimation.stop();
            fadeInAnimation.stop();
            fadeOutAnimation.stop();
            alpha    = 0;
            progress = 0;
        }
    }
}
