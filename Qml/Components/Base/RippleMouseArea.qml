import QtQuick

import qs.Core.Configs
import qs.Services.Theme

MouseArea {
    id: area

    readonly property bool isHovered: area.enabled && area.visible && area.hoverEnabled && hoverHandler.hovered
    readonly property bool isPressed: area.enabled && area.visible && area.containsPress

    property real          clickOpacity: 0.2
    property alias         glitterStrength: rippleEffect.glitterStrength
    property real          hoverOpacity: 0.08
    property alias         layerColor: stateLayer.color
    property alias         layerRadius: stateLayer.radius
    property alias         layerRect: stateLayer
    property alias         rippleColor: rippleEffect.color
    property alias         rippleOpacity: rippleEffect.rippleOpacity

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
        color: ColorsService.m3Colors.m3Primary
        opacity: area.isPressed ? area.clickOpacity : (area.isHovered ? area.hoverOpacity : 0)
        radius: Appearance.rounding.small
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }
    }

    RippleEffect {
        id: rippleEffect

        anchors.fill: stateLayer
        radius: stateLayer.radius
        visible: area.enabled
    }
}
