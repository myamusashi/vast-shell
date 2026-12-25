pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property real distributedSegmentWidth: model.length > 0 ? Math.floor((width - (model.length - 1) * segmentSpacing) / model.length) : 0
    readonly property bool isStandardGroup: variant === "standard"
    readonly property int  segmentSpacing: isStandardGroup ? (compact ? 6 : 8) : 2
    readonly property real segmentWidth: {
        let maxWidth = 0;
        for (let i = 0; i < reportedSegmentWidths.length; ++i)
            maxWidth = Math.max(maxWidth, reportedSegmentWidths[i]);
        return maxWidth;
    }

    property bool          compact: false
    property int           currentIndex: 0
    property bool          fillWidth: false
    property var           model: []
    property int           pressedIndex: -1
    property var           reportedSegmentWidths: []
    property color         selectedColor: ColorsService.m3Colors.m3SecondaryContainer
    property color         selectedContentColor: ColorsService.m3Colors.m3OnSecondaryContainer
    property int           textSize: compact ? Appearance.fonts.size.medium : Appearance.fonts.size.normal
    property color         unselectedColor: ColorsService.m3Colors.m3SurfaceContainerHigh
    property color         unselectedContentColor: ColorsService.m3Colors.m3OnSurfaceVariant
    property string        variant: "connected"

    signal                 clicked(int index)

    function               reportSegmentWidth(index: int, reportedWidth: real): void {
        const widths = reportedSegmentWidths.slice();
        if (widths[index] === reportedWidth)
            return;
        widths[index]         = reportedWidth;
        reportedSegmentWidths = widths;
    }

    function               widthOffsetFor(segmentIndex: int, baseWidth: real): real {
        if (!isStandardGroup || pressedIndex < 0 || model.length <= 1)
            return 0;
        const delta = Math.round(baseWidth * 0.12);
        if (segmentIndex === pressedIndex)
            return delta;
        const leftNeighbor  = pressedIndex - 1;
        const rightNeighbor = pressedIndex + 1;
        const neighborCount = (leftNeighbor >= 0 ? 1 : 0) + (rightNeighbor < model.length ? 1 : 0);
        if (neighborCount > 0 && (segmentIndex === leftNeighbor || segmentIndex === rightNeighbor))
            return -Math.round(delta / neighborCount);
        return 0;
    }

    implicitHeight: compact ? 30 : 32
    implicitWidth: segmentRow.implicitWidth
    opacity: enabled ? 1 : 0.38
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }

    Row {
        id: segmentRow

        spacing: root.segmentSpacing

        Repeater {
            id: segmentRepeater

            model: root.model
            delegate: Segment {}
        }
    }

    component Segment: Item {
        id: segment

        required property int      index
        required property var      modelData

        readonly property real     baseWidth: root.fillWidth ? root.distributedSegmentWidth : root.segmentWidth
        readonly property color    contentColor: isSelected ? root.selectedContentColor : root.unselectedContentColor
        readonly property bool     isFirst: index === 0
        readonly property bool     isLast: index === root.model.length - 1
        readonly property bool     isSelected: root.currentIndex === index
        readonly property string   label: typeof modelData === "string" ? modelData : (modelData.label ?? "")
        readonly property real     preferredWidth: contentRow.implicitWidth + (root.compact ? 22 : 32)
        readonly property string   segmentIconName: typeof modelData === "string" ? "" : (modelData.icon ?? "")
        readonly property IconPair segmentThemedIcon: typeof modelData === "string" ? null : (modelData.themedIcon ?? null)
        readonly property real     targetInnerRadius: {
            if (root.isStandardGroup)
                return pressed ? Appearance.rounding.smallToken : (isSelected ? Appearance.rounding.medium : height * 0.5);
            if (isSelected)
                return height * 0.5;
            if (pressed)
                return Appearance.rounding.extraSmall;
            return root.compact ? Appearance.rounding.extraSmall : Appearance.rounding.smallToken;
        }
        readonly property real     targetOuterRadius: {
            if (root.isStandardGroup)
                return pressed ? Appearance.rounding.smallToken : (isSelected ? Appearance.rounding.medium : height * 0.5);
            return Appearance.rounding.full;
        }

        property bool              hovered: segmentHoverHandler.hovered
        property bool              pressed: segmentTapHandler.pressed

        function                   moveFocus(delta: int): void {
            const target = segmentRepeater.itemAt(index + delta);
            if (target)
                target.forceActiveFocus();
        }

        function                   select(): void {
            if (!root.enabled)
                return;
            root.clicked(index);
        }

        activeFocusOnTab: root.enabled
        height: root.height
        width: Math.max(24, baseWidth + root.widthOffsetFor(index, baseWidth))
        Behavior on width {
            enabled: root.isStandardGroup

            SpatialAnim {
                speed: SpatialAnim.Default
            }
        }
        Component.onCompleted: root.reportSegmentWidth(index, preferredWidth)
        Component.onDestruction: {
            if (root.pressedIndex === index)
                root.pressedIndex = -1;
            root.reportSegmentWidth(index, 0);
        }
        Keys.onLeftPressed: event => {
            moveFocus(-1);
            event.accepted = true;
        }
        Keys.onReturnPressed: event => {
            segmentRipple.burst(width * 0.5, height * 0.5);
            select();
            event.accepted = true;
        }
        Keys.onRightPressed: event => {
            moveFocus(1);
            event.accepted = true;
        }
        Keys.onSpacePressed: event => {
            segmentRipple.burst(width * 0.5, height * 0.5);
            select();
            event.accepted = true;
        }
        onPreferredWidthChanged: root.reportSegmentWidth(index, preferredWidth)
        onPressedChanged: {
            if (pressed)
                root.pressedIndex = index;
            else if (root.pressedIndex === index)
                root.pressedIndex = -1;
        }

        StyledRect {
            id: segmentBackground

            anchors.fill: parent
            bottomLeftRadius: segment.isFirst ? segment.targetOuterRadius : segment.targetInnerRadius
            bottomRightRadius: segment.isLast ? segment.targetOuterRadius : segment.targetInnerRadius
            color: segment.isSelected ? root.selectedColor : root.unselectedColor
            topLeftRadius: segment.isFirst ? segment.targetOuterRadius : segment.targetInnerRadius
            topRightRadius: segment.isLast ? segment.targetOuterRadius : segment.targetInnerRadius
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
        }

        StateLayer {
            anchors.fill: parent
            bottomLeftRadius: segmentBackground.bottomLeftRadius
            bottomRightRadius: segmentBackground.bottomRightRadius
            color: segment.contentColor
            layerEnabled: segment.enabled
            layerFocused: segment.activeFocus
            layerHovered: segment.hovered
            layerPressed: segment.pressed
            topLeftRadius: segmentBackground.topLeftRadius
            topRightRadius: segmentBackground.topRightRadius
        }

        RippleEffect {
            id: segmentRipple

            anchors.fill: parent
            bottomLeftRadius: segmentBackground.bottomLeftRadius
            bottomRightRadius: segmentBackground.bottomRightRadius
            color: segment.contentColor
            topLeftRadius: segmentBackground.topLeftRadius
            topRightRadius: segmentBackground.topRightRadius
            visible: root.enabled
        }

        FocusRing {
            active: root.enabled && segment.activeFocus
            bottomLeftRadius: segmentBackground.bottomLeftRadius
            bottomRightRadius: segmentBackground.bottomRightRadius
            topLeftRadius: segmentBackground.topLeftRadius
            topRightRadius: segmentBackground.topRightRadius
        }

        RowLayout {
            id: contentRow

            anchors.centerIn: parent
            spacing: root.compact ? 5 : 8
            width: Math.min(implicitWidth, Math.max(0, parent.width - 16))

            Icon {
                color: segment.contentColor
                filled: segment.isSelected
                font.pixelSize: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.2)
                icon: segment.segmentIconName
                themedIcon: segment.segmentThemedIcon
                visible: segment.segmentThemedIcon !== null || segment.segmentIconName !== ""
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                color: segment.contentColor
                elide: Text.ElideRight
                font.pixelSize: root.textSize
                font.weight: segment.isSelected ? Font.DemiBold : Font.Medium
                grade: segment.isSelected ? 40 : 0
                horizontalAlignment: Text.AlignHCenter
                text: segment.label
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }
        }

        HoverHandler {
            id: segmentHoverHandler

            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TapHandler {
            id: segmentTapHandler

            enabled: root.enabled
            onCanceled: segmentRipple.cancel()
            onPressedChanged: {
                if (pressed)
                    segmentRipple.press(point.pressPosition.x, point.pressPosition.y);
                else
                    segmentRipple.release();
            }
            onTapped: segment.select()
        }
    }
}
