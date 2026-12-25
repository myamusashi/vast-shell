pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property real effectiveAmplitude: active ? waveAmplitude : 0
    readonly property real radius: Math.max(0, Math.min(width, height) * 0.5 - strokeHalfWidth - waveAmplitude - padding)
    readonly property real strokeHalfWidth: strokeWidth * 0.5

    property bool          active: true
    property color         activeColor: ColorsService.m3Colors.m3Primary
    property real          animatedAmplitude: effectiveAmplitude
    property real          animatedProgress: indeterminate ? indeterminateSweep : progress
    property color         inactiveColor: ColorsService.m3Colors.m3OnSurfaceVariant
    property bool          indeterminate: false
    property real          indeterminateRotation: 0
    property real          indeterminateSweep: 0.28
    property real          padding: 2.0
    property real          progress: 0.0
    property real          strokeWidth: 3.0
    property real          trackGap: 4
    property real          waveAmplitude: 1.6
    property int           waveFrequency: Math.max(4, Math.round(2 * Math.PI * radius / 15))
    property real          wavePeriod: 2.0
    property real          wavePhase: 0.0

    implicitHeight: 32
    implicitWidth: 32
    Behavior on animatedAmplitude {
        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }
    Behavior on animatedProgress {
        enabled: !root.indeterminate

        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }

    FrameAnimation {
        running: root.visible && (root.active || root.indeterminate)
        onTriggered: {
            if (root.active)
                root.wavePhase = (root.wavePhase + Math.PI * 2 * frameTime / root.wavePeriod) % (Math.PI * 2);
            if (root.indeterminate)
                root.indeterminateRotation = (root.indeterminateRotation + 200 * frameTime) % 360;
        }
    }

    SequentialAnimation {
        loops: Animation.Infinite
        running: root.visible && root.indeterminate

        SpatialAnim {
            from: 0.16
            property: "indeterminateSweep"
            speed: SpatialAnim.Slow
            target: root
            to: 0.72
        }

        SpatialAnim {
            from: 0.72
            property: "indeterminateSweep"
            speed: SpatialAnim.Slow
            target: root
            to: 0.16
        }
    }

    ShaderEffect {
        property color    activeColor: root.activeColor
        property color    inactiveColor: root.inactiveColor
        property real     progress: root.animatedProgress
        property real     radius: root.radius
        property vector2d resolution: Qt.vector2d(width, height)
        property real     strokeHalfWidth: root.strokeHalfWidth
        property real     trackGap: root.trackGap
        property real     waveAmplitude: root.animatedAmplitude
        property real     waveFrequency: root.waveFrequency
        property real     wavePhase: root.wavePhase

        anchors.fill: parent
        fragmentShader: Paths.projectRoot + "/Assets/shaders/circleWave.frag.qsb"
        rotation: root.indeterminate ? root.indeterminateRotation : 0
    }
}
