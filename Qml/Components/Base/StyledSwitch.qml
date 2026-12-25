pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Switch {
    id: root

    property IconPair checkedIcon: IconMap.check
    property bool     showCheckedIcon: true
    property bool     showUncheckedIcon: false
    property IconPair uncheckedIcon: IconMap.close

    hoverEnabled: true
    indicator: Rectangle {
        id: track

        readonly property color resolvedHandleColor: {
            if (!root.enabled)
                return root.checked ? ColorsService.m3Colors.m3Surface : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
            if (root.checked)
                return root.down || root.hovered ? ColorsService.m3Colors.m3PrimaryContainer : ColorsService.m3Colors.m3OnPrimary;
            return root.down || root.hovered ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3Outline;
        }
        readonly property real  targetHandleSize: {
            if (root.down && root.enabled)
                return 28;
            if (root.checked || root.showUncheckedIcon)
                return 24;
            return 16;
        }
        readonly property real  targetHandleX: root.checked ? (width - targetHandleSize - (32 - targetHandleSize) * 0.5) : ((32 - targetHandleSize) * 0.5)

        border.color: {
            if (root.checked)
                return "transparent";
            return root.enabled ? ColorsService.m3Colors.m3Outline : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12);
        }
        border.width: 2
        color: {
            if (!root.enabled)
                return root.checked ? Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12) : Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.12);
            return root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3SurfaceContainerHighest;
        }
        implicitHeight: 32
        implicitWidth: 52
        radius: Appearance.rounding.full
        // Compact layouts can allocate exactly the track width.
        x: Math.max(0, Math.min(root.leftPadding, root.width - width))
        y: parent.height / 2 - height / 2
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

        FocusRing {
            active: root.enabled && root.visualFocus
            radius: Appearance.rounding.full
        }

        Item {
            id: handleAnchor

            height: 40
            width: 40
            x: handle.x + handle.width * 0.5 - width * 0.5
            y: handle.y + handle.height * 0.5 - height * 0.5

            StateLayer {
                anchors.fill: parent
                color: root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
                layerEnabled: root.enabled
                layerFocused: root.visualFocus
                layerHovered: root.hovered
                layerPressed: root.down
                radius: Appearance.rounding.full
            }

            RippleEffect {
                id: thumbRipple

                anchors.fill: parent
                color: root.checked ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
                radius: Appearance.rounding.full
                visible: root.enabled
            }
        }

        Rectangle {
            id: handle

            color: track.resolvedHandleColor
            height: track.targetHandleSize
            radius: Appearance.rounding.full
            width: track.targetHandleSize
            x: track.targetHandleX
            y: (parent.height - height) * 0.5
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
            Behavior on height {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on width {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on x {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }

            Icon {
                id: checkedGlyph

                anchors.centerIn: parent
                color: root.enabled ? ColorsService.m3Colors.m3OnPrimaryContainer : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
                font.pixelSize: 16
                opacity: root.showCheckedIcon && root.checked ? 1 : 0
                scale: root.showCheckedIcon && root.checked ? 1 : 0.4
                themedIcon: root.checkedIcon
                visible: opacity > 0.01
                weight: 600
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

            Icon {
                id: uncheckedGlyph

                anchors.centerIn: parent
                color: root.enabled ? ColorsService.m3Colors.m3SurfaceContainerHighest : Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.38)
                font.pixelSize: 16
                opacity: root.showUncheckedIcon && !root.checked ? 1 : 0
                scale: root.showUncheckedIcon && !root.checked ? 1 : 0.4
                themedIcon: root.uncheckedIcon
                visible: opacity > 0.01
                weight: 600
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
    onDownChanged: {
        if (!enabled)
            return;
        if (down)
            thumbRipple.press(thumbRipple.width * 0.5, thumbRipple.height * 0.5);
        else
            thumbRipple.release();
    }

    HoverHandler {
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
