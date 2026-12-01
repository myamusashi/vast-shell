pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Utils

Item {
    id: root

    readonly property int    activePasses: Math.max(0, Math.min(4, root.passes))
    readonly property bool   blurActive: root.source !== null && root.radius > 0 && root.activePasses > 0 && root.width > 0 && root.height > 0
    readonly property string downsampleShader: Paths.projectRoot + "/Assets/shaders/kawaseDownsample.frag.qsb"
    readonly property real   effectiveOffset: Math.max(0.0, root.radius / 12.0)
    readonly property size   levelFourSize: Qt.size(Math.max(1, Math.round(root.levelThreeSize.width * 0.5)), Math.max(1, Math.round(root.levelThreeSize.height * 0.5)))
    readonly property size   levelOneSize: Qt.size(Math.max(1, Math.round(root.width * root.downsampleScale)), Math.max(1, Math.round(root.height * root.downsampleScale)))
    readonly property size   levelThreeSize: Qt.size(Math.max(1, Math.round(root.levelTwoSize.width * 0.5)), Math.max(1, Math.round(root.levelTwoSize.height * 0.5)))
    readonly property size   levelTwoSize: Qt.size(Math.max(1, Math.round(root.levelOneSize.width * 0.5)), Math.max(1, Math.round(root.levelOneSize.height * 0.5)))
    readonly property string upsampleShader: Paths.projectRoot + "/Assets/shaders/kawaseUpsample.frag.qsb"

    property real            downsampleScale: 0.5
    property int             passes: 3
    property real            radius: 24
    property Item            source: null

    ShaderEffectSource {
        id: directSource

        anchors.fill: parent
        hideSource: false
        live: root.visible && !root.blurActive && root.source !== null
        smooth: true
        sourceItem: !root.blurActive ? root.source : null
        visible: !root.blurActive && root.source !== null
    }

    // Capture the source once at half resolution before the downsample pyramid
    // so the first shader pass never samples a full-resolution framebuffer.
    ShaderEffectSource {
        id: baseSource

        hideSource: false
        live: root.visible && root.blurActive
        smooth: true
        sourceItem: root.blurActive ? root.source : null
        textureSize: root.levelOneSize
        visible: false
    }

    ShaderEffect {
        id: downsampleOne

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelOneSize.width, 0.5 / root.levelOneSize.height)
        property real     offset: root.effectiveOffset
        property var      source: baseSource

        fragmentShader: root.downsampleShader
        height: root.levelOneSize.height
        visible: false
        width: root.levelOneSize.width
    }

    ShaderEffectSource {
        id: downsampleOneTexture

        hideSource: false
        live: root.visible && root.blurActive
        smooth: true
        sourceItem: root.blurActive ? downsampleOne : null
        textureSize: root.levelOneSize
        visible: false
    }

    ShaderEffect {
        id: downsampleTwo

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelOneSize.width, 0.5 / root.levelOneSize.height)
        property real     offset: root.effectiveOffset
        property var      source: downsampleOneTexture

        fragmentShader: root.downsampleShader
        height: root.levelTwoSize.height
        visible: false
        width: root.levelTwoSize.width
    }

    ShaderEffectSource {
        id: downsampleTwoTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 2
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 2 ? downsampleTwo : null
        textureSize: root.levelTwoSize
        visible: false
    }

    ShaderEffect {
        id: downsampleThree

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelTwoSize.width, 0.5 / root.levelTwoSize.height)
        property real     offset: root.effectiveOffset
        property var      source: downsampleTwoTexture

        fragmentShader: root.downsampleShader
        height: root.levelThreeSize.height
        visible: false
        width: root.levelThreeSize.width
    }

    ShaderEffectSource {
        id: downsampleThreeTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 3
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 3 ? downsampleThree : null
        textureSize: root.levelThreeSize
        visible: false
    }

    ShaderEffect {
        id: downsampleFour

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelThreeSize.width, 0.5 / root.levelThreeSize.height)
        property real     offset: root.effectiveOffset
        property var      source: downsampleThreeTexture

        fragmentShader: root.downsampleShader
        height: root.levelFourSize.height
        visible: false
        width: root.levelFourSize.width
    }

    ShaderEffectSource {
        id: downsampleFourTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 4
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 4 ? downsampleFour : null
        textureSize: root.levelFourSize
        visible: false
    }

    ShaderEffect {
        id: upsampleFour

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelFourSize.width, 0.5 / root.levelFourSize.height)
        property real     offset: root.effectiveOffset
        property var      source: downsampleFourTexture

        fragmentShader: root.upsampleShader
        height: root.levelThreeSize.height
        visible: false
        width: root.levelThreeSize.width
    }

    ShaderEffectSource {
        id: upsampleFourTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 4
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 4 ? upsampleFour : null
        textureSize: root.levelThreeSize
        visible: false
    }

    ShaderEffect {
        id: upsampleThree

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelThreeSize.width, 0.5 / root.levelThreeSize.height)
        property real     offset: root.effectiveOffset
        property var      source: root.activePasses >= 4 ? upsampleFourTexture : downsampleThreeTexture

        fragmentShader: root.upsampleShader
        height: root.levelTwoSize.height
        visible: false
        width: root.levelTwoSize.width
    }

    ShaderEffectSource {
        id: upsampleThreeTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 3
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 3 ? upsampleThree : null
        textureSize: root.levelTwoSize
        visible: false
    }

    ShaderEffect {
        id: upsampleTwo

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelTwoSize.width, 0.5 / root.levelTwoSize.height)
        property real     offset: root.effectiveOffset
        property var      source: root.activePasses >= 3 ? upsampleThreeTexture : downsampleTwoTexture

        fragmentShader: root.upsampleShader
        height: root.levelOneSize.height
        visible: false
        width: root.levelOneSize.width
    }

    ShaderEffectSource {
        id: upsampleTwoTexture

        hideSource: false
        live: root.visible && root.blurActive && root.activePasses >= 2
        smooth: true
        sourceItem: root.blurActive && root.activePasses >= 2 ? upsampleTwo : null
        textureSize: root.levelOneSize
        visible: false
    }

    ShaderEffect {
        id: upsampleFinal

        property vector2d halfPixel: Qt.vector2d(0.5 / root.levelOneSize.width, 0.5 / root.levelOneSize.height)
        property real     offset: root.effectiveOffset
        property var      source: root.activePasses >= 2 ? upsampleTwoTexture : downsampleOneTexture

        anchors.fill: parent
        fragmentShader: root.upsampleShader
        visible: root.blurActive
    }
}
