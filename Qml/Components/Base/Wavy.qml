pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Slider {
    id: slider

    readonly property bool isWaveForm: Configs.mediaPlayer.sliderType === "WaveForm"
    readonly property bool isWavy: Configs.mediaPlayer.sliderType === "Wavy"
    readonly property int  stepCount: slider.pressed ? Math.ceil(width / 2.0) : Math.ceil(width / 0.6)

    property bool          active: true
    property color         activeColor: ColorsService.m3Colors.m3Primary
    property real          effectiveWaveRamp: slider.waveRamp
    property bool          enableWave: true
    property color         inactiveColor: ColorsService.m3Colors.m3SecondaryContainer
    property int           separatorWidth: 8

    // Wavy
    property int           waveAmplitude: 3
    property real          waveAnimPhase: 0.0
    property real          waveFloor: 0.44

    // WaveForm
    property real          waveFreqBeach: 3.8
    property real          waveFrequency: 9.0
    property real          waveMaxAmpRatio: 0.50
    property real          wavePhaseBeach: 0.0
    property real          wavePow: 0.90
    property real          waveRamp: 0.1
    property real          waveRampIn: 0.1
    property real          waveTransition: 1.0

    antialiasing: true
    hoverEnabled: true
    smooth: true
    snapMode: Slider.NoSnap
    background: Item {
        id: bgTrack

        readonly property real activeEnd: Math.max(0, width * slider.visualPosition - slider.separatorWidth * 0.5)
        readonly property real inactiveStart: Math.min(width, width * slider.visualPosition + slider.separatorWidth * 0.5)

        implicitHeight: 40
        width: slider.availableWidth
        x: slider.leftPadding
        y: slider.topPadding + slider.availableHeight / 2 - height / 2

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            color: slider.inactiveColor
            height: slider.isWaveForm ? 2.5 : 3
            opacity: slider.isWaveForm ? 0.55 : 1.0
            radius: height / 2
            visible: width > 0
            width: Math.max(0, bgTrack.width - bgTrack.inactiveStart)
            x: bgTrack.inactiveStart
        }

        Loader {
            active: slider.isWavy
            anchors.verticalCenter: parent.verticalCenter
            height: Math.ceil(slider.waveAmplitude * 2 + 8)
            visible: width > 0
            width: bgTrack.activeEnd
            x: 0
            sourceComponent: wavyShaderComponent
        }

        Component {
            id: wavyShaderComponent

            ShaderEffect {
                property color activeColor: slider.activeColor
                property real  activeEnd: width
                property real  centerY: height * 0.5
                property real  effectWidth: width
                property color inactiveColor: "transparent"
                property real  inactiveStart: width + 1.0
                property real  strokeHalfWidth: 0.75
                property real  waveAmplitude: slider.waveAmplitude * slider.waveTransition
                property real  waveFrequency: slider.waveFrequency * (width / Math.max(bgTrack.width, 1))
                property real  wavePhase: slider.waveAnimPhase

                blending: true
                fragmentShader: Paths.projectRoot + "/Assets/shaders/wavy.frag.qsb"
            }
        }

        Loader {
            active: slider.isWaveForm
            anchors.verticalCenter: parent.verticalCenter
            height: bgTrack.height
            visible: width > 0
            width: bgTrack.activeEnd
            x: 0
            sourceComponent: waveFormShaderComponent
        }
    }
    Behavior on effectiveWaveRamp {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    handle: Item {
        id: handleRoot

        implicitHeight: 40
        implicitWidth: 22
        x: slider.leftPadding + slider.visualPosition * slider.availableWidth - implicitWidth / 2
        y: slider.topPadding + slider.availableHeight / 2 - implicitHeight / 2

        StateLayer {
            anchors.centerIn: parent
            color: slider.activeColor
            height: 30
            layerEnabled: slider.enabled
            layerFocused: slider.visualFocus
            layerHovered: slider.hovered
            layerPressed: slider.pressed
            radius: Appearance.rounding.full
            width: 22
        }

        Rectangle {
            id: thumbPill

            anchors.centerIn: parent
            color: slider.activeColor
            height: slider.pressed ? 24 : 20
            radius: Appearance.rounding.full
            visible: slider.isWavy || slider.isWaveForm
            width: slider.pressed ? 3 : 5
            Behavior on height {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on width {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }

            FocusRing {
                active: slider.enabled && slider.visualFocus
                outerOffset: 2
                radius: Appearance.rounding.full
            }
        }
    }
    Behavior on waveTransition {
        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }
    onEnableWaveChanged: waveTransition = enableWave ? 1.0 : 0.0

    // FrameAnimation adds a fixed delta every frame regardless of the current
    // wavePhase value, so pause/resume has zero effect on perceived speed.
    // fmod keeps the value in [0, 2π] without ever accumulating float error

    FrameAnimation {
        id: wavyPhaseDriver

        running: slider.enableWave && slider.active && slider.visible && slider.isWavy

        // 2000ms full cycle → 2π / 2.0 radians per second
        onTriggered: slider.waveAnimPhase = (slider.waveAnimPhase + Math.PI * 2 * frameTime / 2.0) % (Math.PI * 2)
    }

    FrameAnimation {
        id: waveFormPhaseDriver

        running: slider.enableWave && slider.active && slider.visible && slider.isWaveForm

        // 3000ms full cycle → 2π / 3.0 radians per second
        onTriggered: slider.wavePhaseBeach = (slider.wavePhaseBeach + Math.PI * 2 * frameTime / 3.0) % (Math.PI * 2)
    }

    Component {
        id: waveFormShaderComponent

        ShaderEffect {
            readonly property real widthScale: bgTrack.width / Math.max(width, 1)

            property color         activeColor: slider.activeColor
            property real          activeEnd: width
            property real          amplitudeFloor: slider.waveFloor
            property real          baselineY: height * 0.5
            property real          effectWidth: width
            property color         inactiveColor: "transparent"
            property real          inactiveStart: width + 1.0
            property real          leadingRamp: slider.waveRampIn * widthScale
            property real          playheadRamp: slider.effectiveWaveRamp * widthScale
            property real          playPosition: 1.0
            property real          shapeExponent: slider.wavePow
            property real          strokeHalfWidth: 0.9
            property real          transitionAmount: slider.waveTransition
            property real          waveAmplitude: height * slider.waveMaxAmpRatio
            property real          waveFrequency: slider.waveFreqBeach * (width / Math.max(bgTrack.width, 1))
            property real          wavePhase: slider.wavePhaseBeach

            blending: true
            fragmentShader: Paths.projectRoot + "/Assets/shaders/waveForm.frag.qsb"
        }
    }
}
