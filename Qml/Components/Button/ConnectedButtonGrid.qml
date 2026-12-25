pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Theme

GridLayout {
    id: connectedGrid

    property bool  checkable: false
    property color checkedColor: ColorsService.m3Colors.m3SecondaryContainer
    property int   checkedIndex: -1
    property color checkedTextColor: ColorsService.m3Colors.m3OnSecondaryContainer
    property bool  compact: false
    property color hoverColor: Qt.alpha(ColorsService.m3Colors.m3SecondaryContainer, 0.45)
    property int   iconType: Icon.Weather
    property color idleColor: ColorsService.m3Colors.m3SurfaceContainerHigh
    property real  innerRadius: Appearance.rounding.extraSmall
    property bool  interactive: true
    property var   model: []
    property real  outerRadius: Appearance.rounding.extraLarge
    property color pressedColor: Qt.alpha(ColorsService.m3Colors.m3SecondaryContainer, 0.6)
    property color textColor: ColorsService.m3Colors.m3OnSurfaceVariant

    signal         buttonClicked(int buttonIndex)

    Layout.fillHeight: false
    Layout.fillWidth: true
    columnSpacing: 2
    columns: 2
    rowSpacing: 2

    Repeater {
        model: connectedGrid.model
        delegate: Rectangle {
            id: button

            required property int   index
            required property var   modelData

            readonly property int   columnIndex: index % connectedGrid.columns
            readonly property color contentColor: isChecked ? connectedGrid.checkedTextColor : connectedGrid.textColor
            readonly property bool  isChecked: connectedGrid.checkable && connectedGrid.checkedIndex === index
            readonly property bool  isFirstColumn: columnIndex === 0
            readonly property bool  isFirstRow: rowIndex === 0
            readonly property bool  isLastColumn: columnIndex === connectedGrid.columns - 1 || index === connectedGrid.model.length - 1
            readonly property bool  isLastRow: rowIndex === lastRowIndex
            readonly property int   lastRowIndex: Math.ceil(connectedGrid.model.length / connectedGrid.columns) - 1
            readonly property int   rowIndex: Math.floor(index / connectedGrid.columns)
            readonly property real  targetInnerRadius: {
                if (isChecked)
                    return Appearance.rounding.medium;
                if (tapHandler.pressed && connectedGrid.interactive)
                    return Appearance.rounding.smallToken;
                return connectedGrid.innerRadius;
            }

            function                activate(): void {
                if (!connectedGrid.interactive)
                    return;
                if (connectedGrid.checkable)
                    connectedGrid.checkedIndex = button.index;
                connectedGrid.buttonClicked(button.index);
            }

            function                cornerRadius(isOuterCorner: bool): real {
                return isOuterCorner ? connectedGrid.outerRadius : targetInnerRadius;
            }

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: connectedGrid.compact ? Math.max(30, Math.ceil(buttonContent.implicitHeight) + Appearance.spacing.small) : Math.ceil(buttonContent.implicitHeight) + Appearance.spacing.large
            Layout.preferredWidth: 0
            activeFocusOnTab: connectedGrid.interactive
            bottomLeftRadius: cornerRadius(isLastRow && isFirstColumn)
            bottomRightRadius: cornerRadius(isLastRow && isLastColumn)
            color: isChecked ? connectedGrid.checkedColor : connectedGrid.idleColor
            topLeftRadius: cornerRadius(isFirstRow && isFirstColumn)
            topRightRadius: cornerRadius(isFirstRow && isLastColumn)
            Behavior on bottomLeftRadius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on bottomRightRadius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
            Behavior on topLeftRadius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on topRightRadius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Keys.onReturnPressed: event => {
                if (connectedGrid.interactive) {
                    cellRipple.burst(width * 0.5, height * 0.5);
                    activate();
                    event.accepted = true;
                }
            }
            Keys.onSpacePressed: event => {
                if (connectedGrid.interactive) {
                    cellRipple.burst(width * 0.5, height * 0.5);
                    activate();
                    event.accepted = true;
                }
            }

            StateLayer {
                anchors.fill: parent
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                color: button.contentColor
                layerEnabled: connectedGrid.interactive
                layerFocused: button.activeFocus
                layerHovered: hoverHandler.hovered
                layerPressed: tapHandler.pressed
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
            }

            RippleEffect {
                id: cellRipple

                anchors.fill: parent
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                color: button.contentColor
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
                visible: connectedGrid.interactive
            }

            FocusRing {
                active: connectedGrid.interactive && button.activeFocus
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                inset: true
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
            }

            RowLayout {
                id: buttonContent

                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 4

                Icon {
                    Layout.alignment: Qt.AlignVCenter
                    color: {
                        if (button.modelData.iconColor !== undefined)
                            return button.modelData.iconColor;
                        return button.contentColor;
                    }
                    filled: button.isChecked
                    font.pixelSize: Appearance.fonts.size.larger
                    icon: button.modelData.icon ?? ""
                    type: connectedGrid.iconType
                    visible: button.modelData.icon !== undefined
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    color: button.contentColor
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    grade: button.isChecked ? 40 : 0
                    horizontalAlignment: Text.AlignHCenter
                    text: button.modelData.label ?? ""
                    visible: button.modelData.label !== undefined
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                }
            }

            HoverHandler {
                id: hoverHandler

                cursorShape: connectedGrid.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                id: tapHandler

                enabled: connectedGrid.interactive
                onCanceled: cellRipple.cancel()
                onPressedChanged: {
                    if (pressed)
                        cellRipple.press(point.pressPosition.x, point.pressPosition.y);
                    else
                        cellRipple.release();
                }
                onTapped: button.activate()
            }

            Tooltip {
                anchorItem: button
                text: button.modelData.tooltip ?? ""
            }
        }
    }
}
