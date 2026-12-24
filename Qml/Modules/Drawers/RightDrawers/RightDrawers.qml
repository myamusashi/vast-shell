pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Modules.Drawers.CaptureScreen
import qs.Modules.Drawers.Osd
import qs.Modules.Drawers.Session
import qs.Modules.Drawers.Weather

Item {
    id: root

    required property ScreenBorder border

    readonly property alias        blurMaskItems: masks.blurMaskItems
    readonly property alias        borderShadowCutouts: masks.borderShadowCutouts
    readonly property real         cornerRadius: Appearance.rounding.normal
    readonly property alias        maskItems: masks.maskItems
    readonly property alias        sessionConfirmDialogOpen: sessionDrawer.showConfirmDialog
    readonly property real         shadowExtent: border.shadowColor.a > 0 ? border.shadowBlur : 0
    readonly property alias        visibleMaskItems: masks.visibleMaskItems

    signal                         keyboardFocusReclaimRequested

    anchors.fill: parent

    RightDrawerLayout {
        id: drawerLayout

        hole: root.border.holeBounds
        isFocusedMonitor: root.border.isFocusedMonitor
        minimumVolumeWidth: volumeDrawer.baseWidth
        preferredCaptureHeight: captureDrawer.implicitHeight
        preferredSessionHeight: sessionDrawer.preferredHeight
        preferredSessionWidth: sessionDrawer.preferredWidth
        preferredVolumeWidth: volumeDrawer.preferredWidth
    }

    RightDrawerMasks {
        id: masks

        layout: drawerLayout
        mainRegion: mainMask
        sessionRegion: sessionMask
        shadowPadding: root.border.shadowPadding
        volumeRegion: volumeMask
    }

    ShaderEffect {
        readonly property vector2d bottomCutout: masks.bottomCutout
        readonly property color    fillColor: GlobalStates.drawerColors
        readonly property vector4d hole: Qt.vector4d(drawerLayout.hole.x, drawerLayout.hole.y, drawerLayout.holeRight, drawerLayout.holeBottom)
        readonly property vector4d mainBounds: mainMask.shaderBounds
        readonly property vector4d mainProfile: mainMask.shaderProfile
        readonly property vector2d origin: Qt.vector2d(x, y)
        readonly property vector2d resolution: Qt.vector2d(width, height)
        readonly property vector2d rightCutout: masks.rightCutout
        readonly property vector4d screenInsets: Qt.vector4d(drawerLayout.hole.x, drawerLayout.hole.y, root.width - drawerLayout.holeRight, root.height - drawerLayout.holeBottom)
        readonly property vector4d sessionBounds: sessionMask.shaderBounds
        readonly property vector4d sessionProfile: sessionMask.shaderProfile
        readonly property real     shadowBlur: root.shadowExtent
        readonly property color    shadowColor: root.border.shadowColor
        readonly property real     shadowSolidity: root.border.shadowSolidity
        readonly property vector2d sideCutout: masks.sideCutout
        readonly property vector2d topCutout: masks.topCutout
        readonly property vector4d volumeBounds: volumeMask.shaderBounds
        readonly property vector4d volumeProfile: volumeMask.shaderProfile

        fragmentShader: Paths.projectRoot + "/Assets/shaders/rightDrawerShape.frag.qsb"
        height: masks.paintBounds.height
        visible: masks.hasDrawers
        width: masks.paintBounds.width
        x: masks.paintBounds.x
        y: masks.paintBounds.y
    }

    RightDrawerRegion {
        id: mainMask

        attachment: drawerLayout.windowEdge
        body: drawerLayout.mainBounds
        bottomCorner: 0
        filletRadius: drawerLayout.filletRadius
        shadowPadding: root.border.shadowPadding
        topCorner: root.cornerRadius * (1 - drawerLayout.weatherReveal)
    }

    RightDrawerRegion {
        id: sessionMask

        attachment: drawerLayout.sideAttachment
        body: drawerLayout.sessionBounds
        filletRadius: drawerLayout.filletRadius
        shadowPadding: root.border.shadowPadding
        topCorner: root.cornerRadius
    }

    RightDrawerRegion {
        id: volumeMask

        attachment: sessionMask.visible ? drawerLayout.sessionBounds : sessionMask.attachment
        body: drawerLayout.volumeBounds
        filletRadius: drawerLayout.filletRadius
        shadowPadding: root.border.shadowPadding
        topCorner: root.cornerRadius
    }

    WeatherDrawer {
        height: drawerLayout.weatherBounds.height
        opened: drawerLayout.weatherOpened
        visible: mainMask.visible && height > 0
        width: drawerLayout.weatherBounds.width
        x: drawerLayout.weatherBounds.x
        y: drawerLayout.weatherBounds.y
    }

    CaptureScreen {
        id: captureDrawer

        height: drawerLayout.captureBounds.height
        opened: drawerLayout.captureOpened
        visible: mainMask.visible && height > 0
        width: drawerLayout.captureBounds.width
        x: drawerLayout.captureBounds.x
        y: drawerLayout.captureBounds.y
    }

    Session {
        id: sessionDrawer

        height: drawerLayout.sessionBounds.height
        openProgress: drawerLayout.sessionReveal
        opened: drawerLayout.sessionOpened
        visible: sessionMask.visible
        width: drawerLayout.sessionBounds.width
        x: drawerLayout.sessionBounds.x
        y: drawerLayout.sessionBounds.y
        onKeyboardFocusReclaimRequested: root.keyboardFocusReclaimRequested()
    }

    VolumeOsd {
        id: volumeDrawer

        height: drawerLayout.volumeBounds.height
        opened: drawerLayout.volumeOpened
        visible: volumeMask.visible
        width: drawerLayout.volumeBounds.width
        x: drawerLayout.volumeBounds.x
        y: drawerLayout.volumeBounds.y
    }
}
