pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property bool   hasLeadingIcon: themedIcon !== null || iconName !== ""
    readonly property bool   isFilterSelected: (variant === "filter" || checkable) && selected
    readonly property bool   isInteractive: interactive && enabled
    readonly property color  resolvedBackgroundColor: {
        if (customBackgroundColor.a > 0)
            return customBackgroundColor;
        if (!enabled)
            return elevated || isFilterSelected ? Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12) : "transparent";
        if (isFilterSelected)
            return ColorsService.m3Colors.m3SecondaryContainer;
        if (elevated)
            return ColorsService.m3Colors.m3SurfaceContainerLow;
        return "transparent";
    }
    readonly property color  resolvedBorderColor: {
        if (customBorderColor.a > 0)
            return customBorderColor;
        if (elevated || isFilterSelected)
            return "transparent";
        return enabled ? ColorsService.m3Colors.m3OutlineVariant : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.12);
    }
    readonly property color  resolvedContentColor: {
        if (customContentColor.a > 0)
            return customContentColor;
        if (!enabled)
            return Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38);
        if (isFilterSelected)
            return ColorsService.m3Colors.m3OnSecondaryContainer;
        return ColorsService.m3Colors.m3OnSurfaceVariant;
    }
    readonly property string resolvedTooltipText: tooltipText !== "" ? tooltipText : (labelItem.truncated ? text : "")
    readonly property real   targetCornerRadius: {
        if (isInteractive && tapHandler.pressed)
            return Appearance.rounding.extraSmall;
        if (pill || isFilterSelected)
            return Appearance.rounding.full;
        return Appearance.rounding.smallToken;
    }

    property bool            checkable: false
    property bool            compact: false
    property color           customBackgroundColor: "transparent"
    property color           customBorderColor: "transparent"
    property color           customContentColor: "transparent"
    property bool            elevated: false
    property string          iconName: ""
    property bool            interactive: true
    property real            maximumWidth: 320
    property bool            monospace: false
    property bool            pill: false
    property bool            removable: false
    property bool            selected: false
    property string          text: ""
    property IconPair        themedIcon: null
    property string          tooltipText: ""
    property string          variant: "assist"

    signal                   clicked
    signal                   removed
    signal                   toggled(bool selected)

    function                 activate(): void {
        if (!isInteractive)
            return;
        if (checkable || variant === "filter") {
            selected = !selected;
            toggled(selected);
        }
        clicked();
    }

    activeFocusOnTab: isInteractive
    implicitHeight: compact ? Math.max(24, contentRow.implicitHeight + 6) : 32
    implicitWidth: Math.min(maximumWidth, contentRow.implicitWidth + (compact ? 16 : 24))
    Keys.onReturnPressed: event => {
        if (isInteractive) {
            chipRipple.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (isInteractive) {
            chipRipple.burst(width * 0.5, height * 0.5);
            activate();
            event.accepted = true;
        }
    }

    Elevation {
        level: root.isInteractive && hoverHandler.hovered && !tapHandler.pressed ? 2 : 1
        radius: background.radius
        visible: root.elevated && root.enabled
    }

    Rectangle {
        id: background

        anchors.fill: parent
        border.color: root.resolvedBorderColor
        border.width: root.resolvedBorderColor.a > 0 ? 1 : 0
        color: root.resolvedBackgroundColor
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

        StateLayer {
            anchors.fill: parent
            color: root.resolvedContentColor
            layerEnabled: root.isInteractive
            layerFocused: root.activeFocus
            layerHovered: hoverHandler.hovered
            layerPressed: tapHandler.pressed
            radius: background.radius
        }

        RippleEffect {
            id: chipRipple

            anchors.fill: parent
            color: root.resolvedContentColor
            radius: background.radius
            visible: root.isInteractive
        }
    }

    FocusRing {
        active: root.isInteractive && root.activeFocus
        radius: background.radius
    }

    RowLayout {
        id: contentRow

        anchors {
            left: parent.left
            leftMargin: root.compact ? 8 : 12
            right: parent.right
            rightMargin: root.removable ? 6 : (root.compact ? 8 : 12)
            verticalCenter: parent.verticalCenter
        }

        spacing: root.compact ? 4 : 6

        Icon {
            Layout.alignment: Qt.AlignVCenter
            color: root.resolvedContentColor
            font.pixelSize: root.compact ? Appearance.fonts.size.normal : 18
            opacity: root.isFilterSelected ? 1 : 0
            scale: root.isFilterSelected ? 1 : 0.4
            themedIcon: IconMap.check
            visible: root.variant === "filter" && opacity > 0.01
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
            Layout.alignment: Qt.AlignVCenter
            color: root.resolvedContentColor
            filled: root.isFilterSelected
            font.pixelSize: root.compact ? Appearance.fonts.size.normal : 18
            icon: root.iconName
            themedIcon: root.themedIcon
            visible: root.hasLeadingIcon && !(root.variant === "filter" && root.isFilterSelected)
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }

        StyledText {
            id: labelItem

            Layout.fillWidth: true
            color: root.resolvedContentColor
            elide: Text.ElideRight
            font.family: root.monospace ? Appearance.fonts.family.mono : Appearance.fonts.family.sans
            font.pixelSize: root.compact ? Appearance.fonts.size.small : Appearance.fonts.size.medium
            font.weight: Font.Medium
            grade: root.isFilterSelected ? 35 : 0
            maximumLineCount: 1
            text: root.text
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }

        Item {
            id: removeButton

            Layout.alignment: Qt.AlignVCenter
            implicitHeight: 18
            implicitWidth: 18
            visible: root.removable

            StateLayer {
                anchors.fill: parent
                color: root.resolvedContentColor
                layerEnabled: root.enabled
                layerHovered: removeHover.hovered
                layerPressed: removeTap.pressed
                radius: Appearance.rounding.full
            }

            Icon {
                anchors.centerIn: parent
                color: root.resolvedContentColor
                font.pixelSize: 14
                themedIcon: IconMap.close
            }

            HoverHandler {
                id: removeHover

                cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                id: removeTap

                enabled: root.enabled
                onTapped: root.removed()
            }
        }
    }

    HoverHandler {
        id: hoverHandler

        cursorShape: root.isInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.isInteractive
    }

    TapHandler {
        id: tapHandler

        enabled: root.isInteractive
        onCanceled: chipRipple.cancel()
        onPressedChanged: {
            if (pressed)
                chipRipple.press(point.pressPosition.x, point.pressPosition.y);
            else
                chipRipple.release();
        }
        onTapped: root.activate()
    }

    Tooltip {
        anchorItem: root
        enabled: root.resolvedTooltipText !== ""
        text: root.resolvedTooltipText
    }
}
