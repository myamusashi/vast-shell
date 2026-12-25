import QtQuick

import qs.Core.Configs
import qs.Services.Theme

MouseArea {
    id: area

    readonly property bool isHovered: area.enabled && area.visible && area.hoverEnabled && hoverHandler.hovered
    readonly property bool isPressed: area.enabled && area.visible && area.containsPress

    property real          bottomLeftRadius: -1
    property real          bottomRightRadius: -1
    property real          clickOpacity: 0.10
    property real          focusOpacity: 0.10
    property alias         glitterStrength: rippleEffect.glitterStrength
    property real          hoverOpacity: 0.08
    property bool          isFocused: false
    property alias         layerColor: stateLayer.color
    property alias         layerRadius: stateLayer.radius
    property alias         layerRect: stateLayer
    property alias         rippleColor: rippleEffect.color
    property alias         rippleOpacity: rippleEffect.rippleOpacity
    property real          topLeftRadius: -1
    property real          topRightRadius: -1

    anchors.fill: parent
    hoverEnabled: true
    onCanceled: rippleEffect.cancel()
    onPressed: mouse => rippleEffect.press(mouse.x, mouse.y)
    onReleased: rippleEffect.release()

    HoverHandler {
        id: hoverHandler

        enabled: area.enabled && area.visible && area.hoverEnabled
    }

    StyledRect {
        id: stateLayer

        anchors.fill: parent
        bottomLeftRadius: area.bottomLeftRadius >= 0 ? area.bottomLeftRadius : radius
        bottomRightRadius: area.bottomRightRadius >= 0 ? area.bottomRightRadius : radius
        color: ColorsService.m3Colors.m3OnSurface
        opacity: area.isPressed ? area.clickOpacity : (area.isFocused ? area.focusOpacity : (area.isHovered ? area.hoverOpacity : 0))
        radius: Appearance.rounding.small
        topLeftRadius: area.topLeftRadius >= 0 ? area.topLeftRadius : radius
        topRightRadius: area.topRightRadius >= 0 ? area.topRightRadius : radius
        visible: opacity > 0.001
        Behavior on opacity {
            EffectsAnim {
                speed: EffectsAnim.Fast
            }
        }
    }

    RippleEffect {
        id: rippleEffect

        anchors.fill: stateLayer
        bottomLeftRadius: area.bottomLeftRadius
        bottomRightRadius: area.bottomRightRadius
        radius: stateLayer.radius
        topLeftRadius: area.topLeftRadius
        topRightRadius: area.topRightRadius
        visible: area.enabled
    }
}
