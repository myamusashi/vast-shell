pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

TextField {
    id: root

    readonly property color         accentColor: hasError ? errorColor : activeFocus ? primaryColor : contentVariantColor
    readonly property real          containerHeight: compact ? 32 : 56
    readonly property bool          counterVisible: showCharacterCounter && maximumLength < 32767
    readonly property bool          hasError: errorText.length > 0
    readonly property bool          hasLeadingIcon: leadingIcon.themedIcon !== null || leadingIcon.name !== ""
    readonly property bool          hasTrailingIcon: trailingIcon.themedIcon !== null || trailingIcon.name !== ""
    readonly property real          horizontalPadding: compact ? Appearance.padding.normal : Appearance.padding.large
    readonly property real          iconInset: compact ? Appearance.margin.small : Appearance.margin.larger
    readonly property real          iconSize: compact ? Appearance.fonts.size.large : Appearance.fonts.size.large * 1.5
    readonly property real          iconTextOffset: iconInset + iconSize + horizontalPadding
    readonly property color         indicatorColor: {
        if (hasError)
            return errorColor;
        if (activeFocus)
            return primaryColor;
        if (hovered)
            return contentColor;
        return outlined ? outlineColor : contentVariantColor;
    }
    readonly property real          inputLineHeight: compact ? 20 : 24
    readonly property bool          labelFloating: activeFocus || length > 0 || preeditText.length > 0
    readonly property IconComponent leadingIcon: IconComponent {
        iconColor: root.contentVariantColor
    }
    readonly property real          supportingAreaHeight: supportingAreaVisible ? supportingTopMargin + supportingLineHeight : 0
    readonly property bool          supportingAreaVisible: hasError || supportingText.length > 0 || counterVisible
    readonly property real          supportingLineHeight: 16
    readonly property real          supportingTopMargin: Appearance.margin.small
    readonly property IconComponent trailingIcon: IconComponent {
        iconColor: root.hasError ? root.errorColor : root.contentVariantColor
        size: Appearance.fonts.size.large
    }

    property bool                   compact: false
    property color                  contentColor: ColorsService.m3Colors.m3OnSurface
    property color                  contentVariantColor: ColorsService.m3Colors.m3OnSurfaceVariant
    property color                  errorColor: ColorsService.m3Colors.m3Error
    property real                   errorShakeOffset: 0
    property string                 errorText: ""
    property bool                   keyboardFocusable: true
    property string                 label: ""
    property color                  outlineColor: ColorsService.m3Colors.m3Outline
    property bool                   outlined: false
    property color                  primaryColor: ColorsService.m3Colors.m3Primary
    property bool                   showCharacterCounter: false
    property string                 supportingText: ""
    property color                  surfaceColor: ColorsService.m3Colors.m3Surface
    property color                  surfaceContainerHighestColor: ColorsService.m3Colors.m3SurfaceContainerHighest

    signal                          trailingIconClicked

    bottomPadding: containerHeight - topPadding - inputLineHeight + supportingAreaHeight
    color: contentColor
    font.letterSpacing: compact ? 0.25 : 0.5
    font.pixelSize: compact ? Appearance.fonts.size.medium : 16
    hoverEnabled: true
    implicitHeight: containerHeight + supportingAreaHeight
    implicitWidth: 210
    leftPadding: hasLeadingIcon ? iconTextOffset : horizontalPadding
    opacity: enabled ? 1 : 0.38
    placeholderTextColor: label.length === 0 || activeFocus ? contentVariantColor : "transparent"
    rightPadding: hasTrailingIcon ? iconTextOffset : horizontalPadding
    selectedTextColor: contentColor
    selectionColor: Qt.alpha(primaryColor, 0.38)
    topPadding: compact ? (outlined || label.length === 0 ? 6 : 12) : (outlined || label.length === 0 ? 16 : 24)
    verticalAlignment: TextInput.AlignVCenter
    onHasErrorChanged: {
        if (hasError)
            errorShakeAnim.restart();
    }
    background: Item {
        x: root.errorShakeOffset

        Rectangle {
            color: root.surfaceContainerHighestColor
            height: root.containerHeight
            topLeftRadius: Appearance.rounding.extraSmall
            topRightRadius: Appearance.rounding.extraSmall
            visible: !root.outlined
            width: parent.width

            StateLayer {
                anchors.fill: parent
                color: root.contentColor
                layerEnabled: root.enabled && !root.activeFocus
                layerHovered: root.hovered
                layerPressed: false
                topLeftRadius: parent.topLeftRadius
                topRightRadius: parent.topRightRadius
            }

            Rectangle {
                anchors.bottom: parent.bottom
                color: root.hasError ? root.errorColor : (root.hovered ? root.contentColor : root.contentVariantColor)
                height: 1
                width: parent.width
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.hasError ? root.errorColor : root.primaryColor
                height: 2
                width: root.activeFocus ? parent.width : 0
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
                Behavior on width {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
            }
        }

        Rectangle {
            border.color: root.hasError ? root.errorColor : (root.hovered ? root.contentColor : root.outlineColor)
            border.width: 1
            color: "transparent"
            height: root.containerHeight
            radius: root.compact ? Appearance.rounding.smallToken : Appearance.rounding.extraSmall
            visible: root.outlined
            width: parent.width
            Behavior on border.color {
                CAnim {
                    speed: CAnim.Fast
                }
            }

            Rectangle {
                anchors.fill: parent
                border.color: root.hasError ? root.errorColor : root.primaryColor
                border.width: 2
                color: "transparent"
                opacity: root.activeFocus ? 1 : 0
                radius: parent.radius
                visible: opacity > 0.01
                Behavior on border.color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
                Behavior on opacity {
                    EffectsAnim {
                        speed: EffectsAnim.Fast
                    }
                }
            }
        }
    }
    cursorDelegate: Rectangle {
        color: root.hasError ? root.errorColor : root.primaryColor
        radius: 1
        visible: root.activeFocus
        width: 2
    }

    SequentialAnimation {
        id: errorShakeAnim

        NumberAnimation {
            duration: 45
            easing.type: Easing.OutQuad
            property: "errorShakeOffset"
            target: root
            to: -4
        }

        NumberAnimation {
            duration: 60
            easing.type: Easing.InOutQuad
            property: "errorShakeOffset"
            target: root
            to: 4
        }

        NumberAnimation {
            duration: 50
            easing.type: Easing.InOutQuad
            property: "errorShakeOffset"
            target: root
            to: -2
        }

        SpatialAnim {
            property: "errorShakeOffset"
            speed: SpatialAnim.Fast
            target: root
            to: 0
        }
    }

    Loader {
        active: root.hasLeadingIcon
        height: root.iconSize
        width: root.iconSize
        x: root.iconInset + root.errorShakeOffset
        y: (root.containerHeight - root.iconSize) / 2
        sourceComponent: Icon {
            color: root.leadingIcon.iconColor
            font.pixelSize: root.leadingIcon.size
            icon: root.leadingIcon.name
            themedIcon: root.leadingIcon.themedIcon
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }
    }

    Loader {
        active: root.hasTrailingIcon
        height: Math.max(root.iconSize, root.compact ? 24 : 32)
        width: Math.max(root.iconSize, root.compact ? 24 : 32)
        x: root.width - root.iconInset - width + (width - root.iconSize) * 0.5 + root.errorShakeOffset
        y: (root.containerHeight - height) / 2
        sourceComponent: Item {
            id: trailingActionHost

            StateLayer {
                anchors.fill: parent
                color: root.trailingIcon.iconColor
                layerEnabled: root.enabled
                layerHovered: trailingHover.hovered
                layerPressed: trailingTap.pressed
                radius: Appearance.rounding.full
            }

            RippleEffect {
                id: trailingRipple

                anchors.fill: parent
                color: root.trailingIcon.iconColor
                radius: Appearance.rounding.full
                visible: root.enabled
            }

            Icon {
                anchors.centerIn: parent
                color: root.trailingIcon.iconColor
                font.pixelSize: root.trailingIcon.size
                icon: root.trailingIcon.name
                themedIcon: root.trailingIcon.themedIcon
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }

            HoverHandler {
                id: trailingHover

                cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                id: trailingTap

                enabled: root.enabled
                onCanceled: trailingRipple.cancel()
                onPressedChanged: {
                    if (pressed)
                        trailingRipple.press(point.pressPosition.x, point.pressPosition.y);
                    else
                        trailingRipple.release();
                }
                onTapped: root.trailingIconClicked()
            }
        }
    }

    Rectangle {
        id: labelContainer

        readonly property real floatingHeight: 16
        readonly property real floatingX: (root.outlined ? root.horizontalPadding : restingX + notchPadding) - notchPadding
        readonly property real notchPadding: root.outlined ? 4 : 0
        readonly property real restingHeight: 24
        readonly property real restingX: (root.hasLeadingIcon ? root.iconTextOffset : root.horizontalPadding) - notchPadding

        color: root.outlined && root.labelFloating ? root.surfaceColor : "transparent"
        height: root.labelFloating ? floatingHeight : restingHeight
        visible: root.label.length > 0
        width: labelText.implicitWidth + notchPadding * 2
        x: (root.labelFloating ? floatingX : restingX) + root.errorShakeOffset
        y: {
            if (!root.labelFloating)
                return (root.containerHeight - height) / 2;
            return root.outlined ? -height / 2 : 8;
        }
        Behavior on x {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Behavior on y {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }

        StyledText {
            id: labelText

            anchors.verticalCenter: parent.verticalCenter
            color: root.accentColor
            font.letterSpacing: root.labelFloating ? 0.4 : 0.5
            font.pixelSize: root.labelFloating ? 12 : 16
            text: root.label
            x: labelContainer.notchPadding
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
            Behavior on font.pixelSize {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }
    }

    StyledText {
        color: root.hasError ? root.errorColor : root.contentVariantColor
        elide: Text.ElideRight
        font.letterSpacing: 0.4
        font.pixelSize: 12
        text: root.hasError ? root.errorText : root.supportingText
        visible: root.hasError || root.supportingText.length > 0
        width: root.width - root.horizontalPadding * 2 - (root.counterVisible ? counterText.implicitWidth + root.horizontalPadding : 0)
        x: root.horizontalPadding + root.errorShakeOffset
        y: root.containerHeight + root.supportingTopMargin
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
    }

    StyledText {
        id: counterText

        color: root.contentVariantColor
        font.letterSpacing: 0.4
        font.pixelSize: 12
        text: root.length + "/" + root.maximumLength
        visible: root.counterVisible
        x: root.width - root.horizontalPadding - implicitWidth
        y: root.containerHeight + root.supportingTopMargin
    }

    component IconComponent: QtObject {
        property color    iconColor: ColorsService.m3Colors.m3OnPrimary
        property string   name: ""
        property double   size: Appearance.fonts.size.extraLarge
        property IconPair themedIcon: null
    }
}
