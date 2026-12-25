pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

CheckBox {
    id: root

    readonly property bool isActiveState: checkState !== Qt.Unchecked

    property bool          displayOnly: false
    property bool          error: false

    activeFocusOnTab: !displayOnly && enabled
    hoverEnabled: !displayOnly
    implicitHeight: displayOnly ? 20 : 40
    implicitWidth: displayOnly ? 20 : Math.max(40, implicitIndicatorWidth + (text !== "" ? spacing + contentItem.implicitWidth : 0))
    padding: 0
    spacing: Appearance.spacing.small
    onDownChanged: {
        if (displayOnly || !enabled)
            return;
        if (down)
            boxRipple.press(boxRipple.width * 0.5, boxRipple.height * 0.5);
        else
            boxRipple.release();
    }
    indicator: Item {
        implicitHeight: root.displayOnly ? 20 : 40
        implicitWidth: root.displayOnly ? 20 : 40
        x: root.leftPadding
        y: (root.height - height) * 0.5

        StateLayer {
            anchors.centerIn: parent
            color: root.error ? ColorsService.m3Colors.m3Error : (root.isActiveState ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface)
            height: 40
            layerEnabled: !root.displayOnly && root.enabled
            layerFocused: root.visualFocus
            layerHovered: root.hovered
            layerPressed: root.down
            radius: Appearance.rounding.full
            visible: !root.displayOnly && opacity > 0.001
            width: 40
        }

        RippleEffect {
            id: boxRipple

            anchors.centerIn: parent
            color: root.error ? ColorsService.m3Colors.m3Error : (root.isActiveState ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface)
            height: 40
            radius: Appearance.rounding.full
            visible: !root.displayOnly && root.enabled
            width: 40
        }

        Rectangle {
            id: box

            anchors.centerIn: parent
            border.color: {
                if (!root.enabled)
                    return root.isActiveState ? "transparent" : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
                if (root.isActiveState)
                    return "transparent";
                return root.error ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant;
            }
            border.width: root.isActiveState ? 0 : 2
            color: {
                if (!root.isActiveState)
                    return "transparent";
                if (!root.enabled)
                    return Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
                return root.error ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary;
            }
            height: 18
            radius: 2
            scale: root.down && !root.displayOnly ? 0.88 : 1.0
            width: 18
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
            Behavior on scale {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }

            FocusRing {
                active: !root.displayOnly && root.enabled && root.visualFocus
                outerOffset: 2
                radius: 2
            }

            Icon {
                anchors.centerIn: parent
                color: root.enabled ? (root.error ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary) : ColorsService.m3Colors.m3Surface
                font.pixelSize: 15
                opacity: root.checkState === Qt.Checked ? 1 : 0
                scale: root.checkState === Qt.Checked ? 1 : 0.35
                themedIcon: IconMap.check
                visible: opacity > 0.01
                weight: 650
                Behavior on opacity {
                    EffectsAnim {
                        speed: EffectsAnim.Fast
                    }
                }
                Behavior on scale {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                color: root.enabled ? (root.error ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary) : ColorsService.m3Colors.m3Surface
                height: 2
                opacity: root.checkState === Qt.PartiallyChecked ? 1 : 0
                radius: 1
                scale: root.checkState === Qt.PartiallyChecked ? 1 : 0.35
                visible: opacity > 0.01
                width: 10
                Behavior on opacity {
                    EffectsAnim {
                        speed: EffectsAnim.Fast
                    }
                }
                Behavior on scale {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
            }
        }
    }
    contentItem: StyledText {
        color: root.enabled ? ColorsService.m3Colors.m3OnSurface : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
        font.pixelSize: Appearance.fonts.size.normal
        leftPadding: root.indicator.width + root.spacing
        text: root.text
        visible: root.text !== ""
    }

    HoverHandler {
        cursorShape: !root.displayOnly && root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: !root.displayOnly
    }
}
