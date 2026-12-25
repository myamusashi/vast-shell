pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic

import qs.Core.Configs
import qs.Services.Theme

RadioButton {
    id: root

    property bool displayOnly: false
    property bool error: false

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
            ringRipple.press(ringRipple.width * 0.5, ringRipple.height * 0.5);
        else
            ringRipple.release();
    }
    indicator: Item {
        implicitHeight: root.displayOnly ? 20 : 40
        implicitWidth: root.displayOnly ? 20 : 40
        x: root.leftPadding
        y: (root.height - height) * 0.5

        StateLayer {
            anchors.centerIn: parent
            color: root.error ? ColorsService.m3Colors.m3Error : (root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface)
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
            id: ringRipple

            anchors.centerIn: parent
            color: root.error ? ColorsService.m3Colors.m3Error : (root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface)
            height: 40
            radius: Appearance.rounding.full
            visible: !root.displayOnly && root.enabled
            width: 40
        }

        Rectangle {
            id: outerRing

            anchors.centerIn: parent
            border.color: {
                if (!root.enabled)
                    return Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
                if (root.error)
                    return ColorsService.m3Colors.m3Error;
                return root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant;
            }
            border.width: 2
            color: "transparent"
            height: 20
            radius: Appearance.rounding.full
            scale: root.down && !root.displayOnly ? 0.90 : 1.0
            width: 20
            Behavior on border.color {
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
                radius: Appearance.rounding.full
            }

            Rectangle {
                anchors.centerIn: parent
                color: {
                    if (!root.enabled)
                        return Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
                    return root.error ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary;
                }
                height: 10
                opacity: root.checked ? 1 : 0
                radius: Appearance.rounding.full
                scale: root.checked ? 1 : 0
                visible: opacity > 0.01
                width: 10
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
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
