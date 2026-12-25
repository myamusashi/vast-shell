pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: root

    readonly property real activeEnd: indeterminate ? Math.min(width, barPosition + barWidth) : Math.min(width, animatedValue * width)
    readonly property real activeStart: indeterminate ? Math.max(0, barPosition) : 0
    readonly property real clampedEnd: activeEnd
    readonly property real clampedStart: activeStart
    readonly property real drawWidth: Math.max(0, activeEnd - activeStart)
    readonly property real effectiveGap: drawWidth > 0 ? trackGap : 0
    readonly property bool isWavyMode: waveAmplitude > 0.001
    readonly property real leadingTrackWidth: Math.max(0, activeStart - effectiveGap)
    readonly property real trailingTrackStart: drawWidth > 0 ? Math.min(width, activeEnd + effectiveGap) : 0
    readonly property real trailingTrackWidth: Math.max(0, width - trailingTrackStart)

    property real          animatedValue: Math.max(0, Math.min(1, value))
    property real          barPosition: 0
    property real          barWidth: root.width * 0.35
    property alias         condition: root.visible
    property real          cornerRadius: height * 0.5
    property bool          indeterminate: true
    property color         indicatorColor: ColorsService.m3Colors.m3Primary
    property bool          showStopIndicator: true
    property bool          thick: false
    property color         trackColor: ColorsService.m3Colors.m3SurfaceContainerHighest
    property real          trackGap: 4
    property real          value: 0.0
    property real          waveAmplitude: 0
    property real          waveAnimationPhase: 0
    property real          waveFrequency: indeterminate ? 8 : Math.max(2, width / 40)
    property real          wavePeriod: 1.0

    Layout.fillWidth: true
    color: "transparent"
    height: thick ? 8 : 4
    visible: false
    Behavior on animatedValue {
        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }

    Rectangle {
        id: leadingTrack

        color: root.trackColor
        height: root.height
        radius: root.cornerRadius
        visible: width > 0
        width: root.leadingTrackWidth
        x: 0
        y: 0
    }

    Rectangle {
        id: background

        color: root.trackColor
        height: root.height
        radius: root.cornerRadius
        visible: width > 0
        width: root.trailingTrackWidth
        x: root.trailingTrackStart
        y: 0
    }

    Rectangle {
        id: stopIndicator

        color: root.indicatorColor
        height: Math.min(root.height, 4)
        opacity: !root.indeterminate && root.showStopIndicator && root.animatedValue < 0.96 ? 1 : 0
        radius: height * 0.5
        visible: opacity > 0.01
        width: height
        x: Math.max(0, root.width - width)
        y: (root.height - height) * 0.5
        Behavior on opacity {
            EffectsAnim {
                speed: EffectsAnim.Fast
            }
        }
    }

    Rectangle {
        id: flatIndicator

        color: root.indicatorColor
        height: root.height
        radius: root.cornerRadius
        visible: !root.isWavyMode && root.drawWidth > 0
        width: root.drawWidth
        x: root.activeStart
        y: 0
    }

    Loader {
        active: root.isWavyMode
        height: root.height + Math.min(root.waveAmplitude, root.height) * 2
        width: root.width
        x: 0
        y: -Math.min(root.waveAmplitude, root.height)
        sourceComponent: ShaderEffect {
            id: indicatorEffect

            readonly property real clampedAmp: Math.min(root.waveAmplitude, root.height)

            property real          barEnd: root.activeEnd
            property real          barStart: root.activeStart
            property real          cornerRadius: root.cornerRadius
            property color         indicatorColor: root.indicatorColor
            property vector2d      resolution: Qt.vector2d(width, height)
            property real          trackHeight: root.height
            property real          waveAmplitude: clampedAmp
            property real          waveFrequency: root.waveFrequency
            property real          wavePhase: root.waveAnimationPhase

            blending: true
            fragmentShader: Paths.projectRoot + "/Assets/shaders/linearProgress.frag.qsb"
        }
    }

    FrameAnimation {
        running: root.isWavyMode && root.visible && root.wavePeriod > 0
        onTriggered: root.waveAnimationPhase = (root.waveAnimationPhase + Math.PI * 2 * frameTime / root.wavePeriod) % (Math.PI * 2)
    }

    SequentialAnimation {
        id: loadingAnimation

        loops: Animation.Infinite
        running: root.visible && root.indeterminate

        ParallelAnimation {

            NAnim {
                duration: Appearance.animations.durations.emphasized
                easing.bezierCurve: Appearance.animations.curves.emphasized
                from: 0
                property: "barWidth"
                target: root
                to: root.width * 0.72
            }

            NAnim {
                duration: Appearance.animations.durations.emphasized
                easing.bezierCurve: Appearance.animations.curves.emphasized
                from: 0
                property: "barPosition"
                target: root
                to: root.width * 0.28
            }
        }

        ParallelAnimation {

            NAnim {
                duration: Appearance.animations.durations.emphasizedDecel
                easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                from: root.width * 0.72
                property: "barWidth"
                target: root
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.emphasizedDecel
                easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                from: root.width * 0.28
                property: "barPosition"
                target: root
                to: root.width
            }
        }
    }
}
