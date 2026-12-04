import QtQuick
import AnotherRipple

import qs.Core.Configs
import qs.Services
import qs.Components.Base

MouseArea {
    id: area

    readonly property bool isHovered: area.enabled && area.visible && area.hoverEnabled && hoverHandler.hovered
    readonly property bool isPressed: area.enabled && area.visible && area.containsPress

    property real          clickOpacity: 0.2
    property real          hoverOpacity: 0.08
    property alias         layerColor: stateLayer.color
    property alias         layerRadius: stateLayer.radius
    property alias         layerRect: stateLayer

    anchors.fill: parent
    hoverEnabled: true
    Component.onCompleted: {
        if (stateLayer.radius === 0)
            stateLayer.radius = Appearance.rounding.small;
    }

    HoverHandler {
        id: hoverHandler

        enabled: area.enabled && area.visible && area.hoverEnabled
    }

    StyledRect {
        id: stateLayer

        anchors.fill: parent
        color: Colours.m3Colors.m3Primary
        opacity: area.isPressed ? area.clickOpacity : (area.isHovered ? area.hoverOpacity : 0)
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }
    }

    SimpleRipple {
        acceptEvent: false
        anchors.fill: stateLayer
        color: Colours.m3Colors.m3OnSurface
        visible: area.enabled
        xClipRadius: stateLayer.radius
        yClipRadius: stateLayer.radius
        onStop: rePaint()
    }
}
