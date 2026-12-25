pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Components.Tooltip

Row {
    id: root

    property int    buttonHeight: 20
    property int    buttonWidth: 24
    property color  containerColor
    property color  contentColor
    property real   disabledContainerOpacity: 0.10
    property real   disabledContentOpacity: 0.38
    property string iconFontFamily: "Material Symbols Rounded"
    property int    iconSize: 15
    property int    innerCornerRadius: 3
    property var    model: []

    signal          buttonClicked(int index)

    spacing: 2

    Repeater {
        model: root.model
        delegate: Rectangle {
            id: button

            required property int  index
            required property var  modelData

            readonly property real fullRadius: height / 2
            readonly property bool isEnabled: modelData.enabled !== false
            readonly property bool isFirst: index === 0
            readonly property bool isLast: index === root.model.length - 1

            property real          innerRadius: tapHandler.pressed && isEnabled ? fullRadius : root.innerCornerRadius

            activeFocusOnTab: isEnabled
            bottomLeftRadius: isFirst ? fullRadius : innerRadius
            bottomRightRadius: isLast ? fullRadius : innerRadius
            color: isEnabled ? root.containerColor : Qt.alpha(root.contentColor, root.disabledContainerOpacity)
            implicitHeight: root.buttonHeight
            implicitWidth: root.buttonWidth
            topLeftRadius: isFirst ? fullRadius : innerRadius
            topRightRadius: isLast ? fullRadius : innerRadius
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
            Behavior on innerRadius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Keys.onReturnPressed: event => {
                if (isEnabled) {
                    buttonRipple.burst(width * 0.5, height * 0.5);
                    root.buttonClicked(button.index);
                    event.accepted = true;
                }
            }
            Keys.onSpacePressed: event => {
                if (isEnabled) {
                    buttonRipple.burst(width * 0.5, height * 0.5);
                    root.buttonClicked(button.index);
                    event.accepted = true;
                }
            }

            StateLayer {
                anchors.fill: parent
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                color: root.contentColor
                layerEnabled: button.isEnabled
                layerFocused: button.activeFocus
                layerHovered: hoverHandler.hovered
                layerPressed: tapHandler.pressed
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
            }

            RippleEffect {
                id: buttonRipple

                anchors.fill: parent
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                color: root.contentColor
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
                visible: button.isEnabled
            }

            FocusRing {
                active: button.isEnabled && button.activeFocus
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                inset: true
                thickness: 2
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
            }

            Icon {
                anchors.centerIn: parent
                color: root.contentColor
                font.pixelSize: root.iconSize
                icon: button.modelData.icon
                opacity: button.isEnabled ? 1 : root.disabledContentOpacity
            }

            HoverHandler {
                id: hoverHandler

                cursorShape: button.isEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                id: tapHandler

                enabled: button.isEnabled
                onCanceled: buttonRipple.cancel()
                onPressedChanged: {
                    if (pressed)
                        buttonRipple.press(point.pressPosition.x, point.pressPosition.y);
                    else
                        buttonRipple.release();
                }
                onTapped: root.buttonClicked(button.index)
            }

            Tooltip {
                anchorItem: button
                text: button.modelData.tooltip ?? ""
            }
        }
    }
}
