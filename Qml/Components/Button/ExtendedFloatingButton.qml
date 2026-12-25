pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property color backgroundColor: enabled || resolvedFillColor.a === 0 ? resolvedFillColor : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12)
    readonly property int   buttonHeight: {
        if (buttonSize === "xs")
            return 32;
        if (buttonSize === "s")
            return 40;
        if (buttonSize === "m")
            return 56;
        if (buttonSize === "l")
            return 96;
        if (buttonSize === "xl")
            return 136;
        return compact ? 30 : 40;
    }
    readonly property bool  hasIcon: icon.themedIcon !== null || icon.name !== ""
    readonly property bool  isOutlinedVariant: outlined || variant === "outlined"
    readonly property bool  isRoundBase: backgroundRadius >= (height > 0 ? height : buttonHeight) * 0.45
    readonly property bool  keyboardFocused: activeFocus
    readonly property real  pressedCornerRadius: {
        const effectiveHeight = height > 0 ? height : buttonHeight;
        if (effectiveHeight >= 96)
            return Appearance.rounding.largeToken;
        if (effectiveHeight >= 56)
            return Appearance.rounding.medium;
        return Appearance.rounding.smallToken;
    }
    readonly property color resolvedContentColor: {
        if (variant === "tonal")
            return ColorsService.m3Colors.m3OnSecondaryContainer;
        if (variant === "elevated")
            return ColorsService.m3Colors.m3Primary;
        if (variant === "outlined" || variant === "text")
            return ColorsService.m3Colors.m3Primary;
        if (variant === "filled")
            return ColorsService.m3Colors.m3OnPrimary;
        return textColor;
    }
    readonly property color resolvedFillColor: {
        if (isOutlinedVariant || variant === "text")
            return "transparent";
        if (variant === "tonal")
            return ColorsService.m3Colors.m3SecondaryContainer;
        if (variant === "elevated")
            return ColorsService.m3Colors.m3SurfaceContainerLow;
        if (variant === "filled")
            return ColorsService.m3Colors.m3Primary;
        return color;
    }
    readonly property real  restingBaseRadius: {
        if (shape === "square") {
            if (buttonHeight >= 96)
                return Appearance.rounding.extraLarge;
            if (buttonHeight >= 56)
                return Appearance.rounding.largeToken;
            return compact ? Appearance.rounding.smallToken : Appearance.rounding.medium;
        }
        return compact ? Appearance.rounding.smallToken : Appearance.rounding.full;
    }
    readonly property real  restingRadius: {
        if (!checkable || !checked)
            return backgroundRadius;
        if (isRoundBase)
            return buttonHeight >= 56 ? Appearance.rounding.largeToken : Appearance.rounding.medium;
        return Appearance.rounding.full;
    }
    readonly property real  targetCornerRadius: enabled && pressed ? pressedCornerRadius : restingRadius

    property real           backgroundRadius: restingBaseRadius
    property string         buttonSize: ""
    property bool           checkable: false
    property bool           checked: false
    property color          color: ColorsService.m3Colors.m3Primary
    property bool           compact: false
    property bool           hovered: hoverHandler.hovered
    property IconComponent  icon: IconComponent {}
    property bool           keyboardFocusable: true
    property bool           outlined: false
    property int            paddingBottom: compact ? 4 : 10
    property int            paddingLeft: compact ? (hasIcon ? 10 : 12) : (hasIcon ? 16 : 16)
    property int            paddingRight: compact ? 12 : 16
    property int            paddingTop: compact ? 4 : 10
    property bool           pressed: tapHandler.pressed
    property color          rippleColor: resolvedContentColor
    property string         shape: "round"
    property int            spacing: compact ? 5 : 8
    property string         text: ""
    property color          textColor: ColorsService.m3Colors.m3OnPrimary
    property int            textSize: compact ? Appearance.fonts.size.medium : Appearance.fonts.size.normal
    property string         variant: ""

    signal                  clicked
    signal                  toggled(bool checked)

    function                activate(): void {
        if (!enabled)
            return;
        if (checkable) {
            checked = !checked;
            toggled(checked);
        }
        clicked();
    }

    implicitHeight: buttonHeight
    implicitWidth: contentRow.implicitWidth + paddingLeft + paddingRight
    opacity: enabled ? 1 : 0.38
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Keys.onEnterPressed: event => {
        if (enabled) {
            rippleEffect.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }
    Keys.onReturnPressed: event => {
        if (enabled) {
            rippleEffect.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (enabled) {
            rippleEffect.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }

    Elevation {
        level: root.hovered && !root.pressed ? 2 : 1
        radius: background.radius
        visible: root.variant === "elevated" && root.enabled
    }

    StyledRect {
        id: background

        anchors.fill: parent
        border.color: root.isOutlinedVariant ? (root.enabled ? ColorsService.m3Colors.m3OutlineVariant : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12)) : "transparent"
        border.width: root.isOutlinedVariant ? 1 : 0
        color: root.backgroundColor
        radius: Math.min(root.targetCornerRadius, Math.min(width, height) * 0.5)
        Behavior on border.color {
            CAnim {
                speed: CAnim.Fast
            }
        }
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
            color: root.rippleColor
            radius: background.radius
            visible: root.enabled
        }
    }

    StateLayer {
        anchors.fill: parent
        color: root.resolvedContentColor
        layerEnabled: root.enabled
        layerFocused: root.keyboardFocused
        layerHovered: root.hovered
        layerPressed: root.pressed
        radius: background.radius
    }

    FocusRing {
        active: root.enabled && root.keyboardFocused
        radius: background.radius
    }

    RowLayout {
        id: contentRow

        anchors.centerIn: parent
        spacing: root.spacing

        Icon {
            id: iconItem

            color: root.variant !== "" ? root.resolvedContentColor : root.icon.color
            filled: root.checkable ? root.checked : root.icon.filled
            font.pixelSize: root.icon.size
            icon: root.icon.name
            themedIcon: root.icon.themedIcon
            visible: root.hasIcon
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }

        Loader {
            id: styledTextLoader

            active: root.text !== ""
            asynchronous: false
            sourceComponent: StyledText {
                color: root.resolvedContentColor
                font.letterSpacing: 0.1
                font.pixelSize: root.textSize
                font.weight: Font.Medium
                grade: root.checkable && root.checked ? 40 : 0
                text: root.text
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }
        }
    }

    HoverHandler {
        id: hoverHandler

        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: tapHandler

        enabled: root.enabled
        onCanceled: rippleEffect.cancel()
        onPressedChanged: {
            if (pressed)
                rippleEffect.press(point.pressPosition.x, point.pressPosition.y);
            else
                rippleEffect.release();
        }
        onTapped: root.activate()
    }

    component IconComponent: QtObject {
        property color    color: ColorsService.m3Colors.m3OnSurface
        property bool     filled: false
        property string   name: ""
        property int      size: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.2)
        property IconPair themedIcon: null
    }
}
