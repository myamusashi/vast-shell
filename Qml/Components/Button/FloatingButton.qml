pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property int   actionButtonHeight: {
        switch (size) {
        case "compact":
            return 30;
        case "xsmall":
        case "small":
            return 32;
        case "regular":
            return 40;
        case "mediumFab":
            return 80;
        case "large":
            return 96;
        case "xlarge":
            return 136;
        default:
            return 56;
        }
    }
    readonly property int   actionButtonIconSize: {
        switch (size) {
        case "compact":
        case "small":
            return 16;
        case "xsmall":
            return 20;
        case "mediumFab":
            return 28;
        case "large":
            return 36;
        case "xlarge":
            return 40;
        default:
            return 24;
        }
    }
    readonly property int   actionButtonRadius: {
        if (shape === "round")
            return Appearance.rounding.full;
        switch (size) {
        case "compact":
            return Appearance.rounding.smallToken;
        case "xsmall":
        case "small":
        case "regular":
            return Appearance.rounding.medium;
        case "mediumFab":
            return Appearance.rounding.largeIncreased;
        case "large":
            return Appearance.rounding.extraLarge;
        case "xlarge":
            return Appearance.rounding.extraLargeIncreased;
        default:
            return Appearance.rounding.largeToken;
        }
    }
    readonly property int   actionButtonSize: actionButtonHeight
    readonly property int   actionButtonWidth: {
        if (widthVariant === "narrow")
            return Math.max(28, Math.round(actionButtonHeight * 0.8));
        if (widthVariant === "wide")
            return Math.round(actionButtonHeight * 1.35);
        return actionButtonHeight;
    }
    readonly property color backgroundColor: isInteractive || color.a === 0 ? color : Qt.alpha(color, 0.12)
    readonly property bool  isInteractive: enabled && buttonEnabled
    readonly property bool  isRoundBase: backgroundRadius >= Math.min(width > 0 ? width : actionButtonWidth, height > 0 ? height : actionButtonHeight) * 0.45
    readonly property bool  keyboardFocused: activeFocus
    readonly property real  pressedCornerRadius: {
        const effectiveHeight = height > 0 ? height : actionButtonHeight;
        if (effectiveHeight >= 96)
            return isRoundBase ? Appearance.rounding.largeIncreased : Appearance.rounding.largeToken;
        if (effectiveHeight >= 56)
            return isRoundBase ? Appearance.rounding.medium : Appearance.rounding.smallToken;
        return isRoundBase ? Appearance.rounding.smallToken : Appearance.rounding.extraSmall;
    }
    readonly property real  restingRadius: {
        if (!checkable || !checked)
            return backgroundRadius;
        if (isRoundBase)
            return actionButtonHeight >= 56 ? Appearance.rounding.largeToken : Appearance.rounding.medium;
        return Appearance.rounding.full;
    }
    readonly property real  targetCornerRadius: isInteractive && pressed ? pressedCornerRadius : restingRadius

    property real           backgroundRadius: actionButtonRadius
    property bool           buttonEnabled: true
    property bool           checkable: false
    property bool           checked: false
    property color          color: ColorsService.m3Colors.m3PrimaryContainer
    property string         disabledTooltipText: ""
    property bool           elevated: size !== "compact"
    property bool           hovered: hoverHandler.hovered
    property IconComponent  icon: IconComponent {}
    property bool           pressed: tapHandler.pressed
    property string         shape: "square"
    property string         size: "medium"
    property bool           spinning: false
    property int            tooltipPosition: Edges.Bottom
    property string         tooltipText: ""
    property string         widthVariant: "default"

    signal                  clicked
    signal                  toggled(bool checked)

    function                activate(): void {
        if (!isInteractive)
            return;
        if (checkable) {
            checked = !checked;
            toggled(checked);
        }
        clicked();
    }

    implicitHeight: actionButtonHeight
    implicitWidth: actionButtonWidth
    opacity: isInteractive ? 1 : 0.38
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Keys.onReturnPressed: event => {
        if (isInteractive) {
            rippleEffect.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (isInteractive) {
            rippleEffect.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }
    onSpinningChanged: {
        if (!spinning) {
            const normalized  = ((iconItem.rotation % 360) + 360) % 360;
            // Snap to normalized angle first so the animation starts from the visible angle.
            iconItem.rotation = normalized;
            // Shortest path back to 0: go forward to 360 if past halfway, then snap to 0 in onFinished.
            resetAnim.to      = normalized > 180 ? 360 : 0;
            resetAnim.restart();
        } else {
            resetAnim.stop();
        }
    }

    SpatialAnim {
        id: resetAnim

        property: "rotation"
        speed: SpatialAnim.Default
        target: iconItem
        onFinished: {
            if (iconItem.rotation >= 359.9)
                iconItem.rotation = 0;
        }
    }

    Elevation {
        level: root.hovered && !root.pressed ? 4 : 3
        radius: background.radius
        visible: root.elevated && root.backgroundColor.a > 0 && root.isInteractive
    }

    ClippingRectangle {
        id: background

        anchors.fill: parent
        color: root.backgroundColor
        radius: Math.min(root.targetCornerRadius, Math.min(width, height) * 0.5)
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        Behavior on radius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }

        RippleEffect {
            id: rippleEffect

            anchors.fill: parent
            color: root.icon.color
            glitterStrength: 0.55
            radius: background.radius
            visible: root.isInteractive
        }
    }

    StateLayer {
        anchors.fill: parent
        color: root.icon.color
        layerEnabled: root.isInteractive
        layerFocused: root.keyboardFocused
        layerHovered: root.hovered
        layerPressed: root.pressed
        radius: background.radius
    }

    FocusRing {
        active: root.isInteractive && root.keyboardFocused
        radius: background.radius
    }

    Icon {
        id: iconItem

        anchors.centerIn: parent
        color: root.icon.color
        filled: root.checkable ? root.checked : root.icon.filled
        font.pixelSize: root.icon.size
        icon: root.icon.name
        themedIcon: root.icon.themedIcon
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        RotationAnimator on rotation {
            duration: Appearance.animations.durations.extraLarge
            easing.type: Easing.Linear
            from: 0
            loops: Animation.Infinite
            running: root.spinning
            to: 360
        }
    }

    HoverHandler {
        id: hoverHandler

        cursorShape: root.isInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: tapHandler

        enabled: root.isInteractive
        onCanceled: rippleEffect.cancel()
        onPressedChanged: {
            if (pressed)
                rippleEffect.press(point.pressPosition.x, point.pressPosition.y);
            else
                rippleEffect.release();
        }
        onTapped: root.activate()
    }

    Tooltip {
        anchorItem: root
        enabled: root.isInteractive ? root.tooltipText.length > 0 : root.disabledTooltipText.length > 0
        position: root.tooltipPosition
        text: !root.isInteractive && root.disabledTooltipText.length > 0 ? root.disabledTooltipText : root.tooltipText
    }

    component IconComponent: QtObject {
        property color    color: ColorsService.m3Colors.m3OnPrimaryContainer
        property bool     filled: false
        property string   name: ""
        property int      size: root.actionButtonIconSize
        property IconPair themedIcon: null
    }
}
