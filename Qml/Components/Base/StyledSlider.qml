pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Slider {
    id: root

    readonly property real availableTrackSize: isHorizontal ? availableWidth - handleGap * 2 : availableHeight - handleGap * 2
    readonly property int  dotCount: stepSize > 0 ? Math.floor((to - from) / stepSize) + 1 : 0
    readonly property real handlePositionRatio: isHorizontal ? visualPosition : (1 - invertedVisualPosition)
    readonly property real handleSize: pressed ? 2 : 4
    readonly property real invertedVisualPosition: 1 - visualPosition
    readonly property bool isHorizontal: orientation === Qt.Horizontal
    readonly property bool isVertical: root.orientation === Qt.Vertical
    readonly property bool popupVisible: showValuePopup && (pressed || (popupOnHoverToo && hovered))
    readonly property real trackInnerRadius: 2
    readonly property real trackOuterRadius: {
        const half = Math.max(0, trackSize * 0.5);
        if (trackSize >= 80)
            return Math.min(half, Appearance.rounding.extraLarge);
        if (trackSize >= 48)
            return Math.min(half, Appearance.rounding.largeToken);
        if (trackSize >= 32)
            return Math.min(half, Appearance.rounding.medium);
        return Math.min(half, Appearance.rounding.smallToken);
    }
    readonly property real trackSize: isHorizontal ? height - trackSizeDiff : width - trackSizeDiff

    property bool          animateChanges: true
    property bool          centered: false
    property alias         emptyRectColor: emptyRect.color
    property alias         emptyRectOpacity: emptyRect.opacity
    property alias         filledRectColor: filledRect.color
    property alias         filledRectOpacity: filledRect.opacity
    property alias         handleColor: handle.color
    property real          handleGap: 6
    property alias         handleOpacity: handle.opacity
    property string        icon: ""
    property int           iconSize: 0
    property int           popupDecimals: 0
    property bool          popupOnHoverToo: false
    property var           popupValueFormat: v => v.toFixed(root.popupDecimals)
    property bool          showStopIndicator: true
    property bool          showValuePopup: true
    property color         snapDotEmptyColor: ColorsService.m3Colors.m3OnSurfaceVariant // qmllint:ignore
    property color         snapDotFilledColor: ColorsService.m3Colors.m3OnPrimary
    property real          snapDotSize: 4
    property bool          snapEnabled: false
    property real          trackSizeDiff: 15
    property int           valueHeight: isHorizontal ? StyledSlider.ContainerSize.M : 200
    property int           valueWidth: isHorizontal ? 200 : StyledSlider.ContainerSize.M

    enum ContainerSize {
        XS = 16,
        S  = 24,
        M  = 40,
        L  = 56,
        XL = 96
    }
    Layout.alignment: isHorizontal ? Qt.AlignHCenter : Qt.AlignVCenter
    bottomPadding: 0
    hoverEnabled: true
    implicitHeight: valueHeight
    implicitWidth: valueWidth
    leftPadding: 0
    padding: 0
    rightPadding: 0
    snapMode: (snapEnabled && stepSize > 0) ? Slider.SnapAlways : Slider.NoSnap
    topPadding: 0
    background: Item {
        height: root.availableHeight
        implicitHeight: root.valueHeight
        implicitWidth: root.valueWidth
        width: root.availableWidth
        x: root.leftPadding
        y: root.topPadding

        Loader {
            id: iconLoader

            readonly property real effectiveIconSize: root.iconSize || Appearance.fonts.size.large
            readonly property real freeHeightVertical: root.handleGap + ((1 - root.invertedVisualPosition) * root.availableTrackSize) - (root.handleSize / 2 + root.handleGap)
            readonly property real freeWidthHorizontal: root.handleGap + ((1 - root.visualPosition) * root.availableTrackSize) - (root.handleSize / 2 + root.handleGap)
            readonly property bool iconInEmpty: root.isHorizontal ? freeWidthHorizontal > iconSpaceNeeded : freeHeightVertical > iconSpaceNeeded
            readonly property real iconSpaceNeeded: effectiveIconSize + 20

            active: root.icon !== ""
            z: 10
            sourceComponent: Icon {
                color: iconLoader.iconInEmpty ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnPrimary
                font.pixelSize: root.iconSize || Appearance.fonts.size.large
                icon: root.icon
            }

            // qmllint disable
            states: [
                State {
                    name: "hFilled"
                    when: root.isHorizontal && !iconLoader.iconInEmpty

                    AnchorChanges {
                        target: iconLoader

                        anchors {
                            bottom: undefined
                            horizontalCenter: undefined
                            left: parent.left
                            right: undefined
                            top: undefined
                            verticalCenter: parent.verticalCenter
                        }
                    }

                    PropertyChanges {
                        anchors.leftMargin: 10
                        target: iconLoader
                    }
                },
                State {
                    name: "hEmpty"
                    when: root.isHorizontal && iconLoader.iconInEmpty

                    AnchorChanges {
                        target: iconLoader

                        anchors {
                            bottom: undefined
                            horizontalCenter: undefined
                            left: undefined
                            right: parent.right
                            top: undefined
                            verticalCenter: parent.verticalCenter
                        }
                    }

                    PropertyChanges {
                        anchors.rightMargin: 10
                        target: iconLoader
                    }
                },
                State {
                    name: "vFilled"
                    when: root.isVertical && !iconLoader.iconInEmpty

                    AnchorChanges {
                        target: iconLoader

                        anchors {
                            bottom: parent.bottom
                            horizontalCenter: parent.horizontalCenter
                            left: undefined
                            right: undefined
                            top: undefined
                            verticalCenter: undefined
                        }
                    }

                    PropertyChanges {
                        anchors.bottomMargin: 10
                        target: iconLoader
                    }
                },
                State {
                    name: "vEmpty"
                    when: root.isVertical && iconLoader.iconInEmpty

                    AnchorChanges {
                        target: iconLoader

                        anchors {
                            bottom: undefined
                            horizontalCenter: parent.horizontalCenter
                            left: undefined
                            right: undefined
                            top: parent.top
                            verticalCenter: undefined
                        }
                    }

                    PropertyChanges {
                        anchors.topMargin: 10
                        target: iconLoader
                    }
                }
            ]
            // qmllint enable

            transitions: Transition {
                enabled: root.animateChanges

                AnchorAnimation {
                    duration: Appearance.animations.durations.expressiveFastSpatial
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    easing.type: Easing.BezierSpline
                }
            }
        }

        StyledRect {
            id: leadingInactiveRect

            readonly property real centerPos: root.handleGap + 0.5 * root.availableTrackSize
            readonly property real endPos: Math.max(0, Math.min(handleCenterPos, centerPos) - (root.handleSize * 0.5 + root.handleGap))
            readonly property real handleCenterPos: root.handleGap + (root.isHorizontal ? root.visualPosition : root.invertedVisualPosition) * root.availableTrackSize

            bottomLeftRadius: root.trackOuterRadius
            bottomRightRadius: root.isHorizontal ? root.trackInnerRadius : root.trackOuterRadius
            color: emptyRect.color
            height: root.isHorizontal ? root.trackSize : endPos
            opacity: emptyRect.opacity
            topLeftRadius: root.trackOuterRadius
            topRightRadius: root.isHorizontal ? root.trackInnerRadius : root.trackInnerRadius
            visible: root.centered && (root.isHorizontal ? width > 0 : height > 0)
            width: root.isHorizontal ? endPos : root.trackSize

            anchors {
                bottom: root.isVertical ? parent.bottom : undefined
                horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
                left: root.isHorizontal ? parent.left : undefined
                verticalCenter: root.isHorizontal ? parent.verticalCenter : undefined
            }
        }

        StyledRect {
            id: filledRect

            readonly property real centeredSpan: Math.max(0, centerEnd - centerStart - (root.handleSize / 2 + root.handleGap))
            readonly property real centerEnd: root.handleGap + Math.max(0.5, root.isHorizontal ? root.visualPosition : root.invertedVisualPosition) * root.availableTrackSize
            readonly property real centerStart: root.handleGap + Math.min(0.5, root.isHorizontal ? root.visualPosition : root.invertedVisualPosition) * root.availableTrackSize
            readonly property real standardSpan: Math.max(0, root.handleGap + ((root.isHorizontal ? root.visualPosition : root.invertedVisualPosition) * root.availableTrackSize) - (root.handleSize / 2 + root.handleGap))

            bottomLeftRadius: root.centered ? root.trackInnerRadius : root.trackOuterRadius
            bottomRightRadius: root.centered ? root.trackInnerRadius : (root.isHorizontal ? root.trackInnerRadius : root.trackOuterRadius)
            color: ColorsService.m3Colors.m3Primary
            height: root.isHorizontal ? root.trackSize : (root.centered ? centeredSpan : standardSpan)
            opacity: 1.0
            topLeftRadius: root.centered ? root.trackInnerRadius : (root.isHorizontal ? root.trackOuterRadius : root.trackInnerRadius)
            topRightRadius: root.centered ? root.trackInnerRadius : root.trackInnerRadius
            visible: root.isHorizontal ? width > 0 : height > 0
            width: root.isHorizontal ? (root.centered ? centeredSpan : standardSpan) : root.trackSize
            x: root.isHorizontal ? (root.centered ? (root.visualPosition >= 0.5 ? (root.handleGap + 0.5 * root.availableTrackSize) : (centerStart + root.handleSize / 2 + root.handleGap)) : 0) : (parent.width - width) * 0.5
            y: root.isVertical ? (root.centered ? (root.invertedVisualPosition >= 0.5 ? (parent.height - centerEnd + root.handleSize / 2 + root.handleGap) : (parent.height - root.handleGap - 0.5 * root.availableTrackSize)) : (parent.height - height)) : (parent.height - height) * 0.5
        }

        StyledRect {
            id: emptyRect

            readonly property real activeMaxRatio: root.centered ? Math.max(0.5, root.isHorizontal ? root.visualPosition : root.invertedVisualPosition) : (root.isHorizontal ? root.visualPosition : root.invertedVisualPosition)
            readonly property real emptySpan: Math.max(0, root.handleGap + ((1 - activeMaxRatio) * root.availableTrackSize) - (root.handleSize / 2 + root.handleGap))

            bottomLeftRadius: root.isHorizontal ? root.trackInnerRadius : root.trackInnerRadius
            bottomRightRadius: root.isHorizontal ? root.trackOuterRadius : root.trackInnerRadius
            color: ColorsService.m3Colors.m3SurfaceContainerHighest
            height: root.isHorizontal ? root.trackSize : emptySpan
            opacity: 1.0
            topLeftRadius: root.isHorizontal ? root.trackInnerRadius : root.trackOuterRadius
            topRightRadius: root.trackOuterRadius
            visible: root.isHorizontal ? width > 0 : height > 0
            width: root.isHorizontal ? emptySpan : root.trackSize

            anchors {
                horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
                right: root.isHorizontal ? parent.right : undefined
                top: root.isVertical ? parent.top : undefined
                verticalCenter: root.isHorizontal ? parent.verticalCenter : undefined
            }
        }

        Rectangle {
            id: endStopIndicator

            readonly property real endRatio: root.isHorizontal ? root.visualPosition : root.invertedVisualPosition

            color: root.snapDotEmptyColor
            height: root.snapDotSize
            opacity: root.showStopIndicator && !root.snapEnabled && endRatio < 0.96 ? 1.0 : 0.0
            radius: root.snapDotSize * 0.5
            visible: opacity > 0.01
            width: root.snapDotSize
            x: root.isHorizontal ? (parent.width - root.snapDotSize - 4) : (parent.width - root.snapDotSize) * 0.5
            y: root.isVertical ? 4 : (parent.height - root.snapDotSize) * 0.5
            z: 5
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
        }

        Repeater {
            model: (root.snapEnabled && root.stepSize > 0) ? root.dotCount : 0
            delegate: Rectangle {
                id: snapDot

                required property int  index

                readonly property bool isFilled: normalPos <= root.visualPosition
                readonly property bool nearHandle: Math.abs(normalPos - root.visualPosition) * root.availableTrackSize < (root.handleGap + root.handleSize)
                readonly property real normalPos: root.dotCount > 1 ? index / (root.dotCount - 1) : 0.5

                color: isFilled ? root.snapDotFilledColor : root.snapDotEmptyColor
                height: root.snapDotSize
                opacity: nearHandle ? 0.0 : 1.0
                radius: root.snapDotSize / 2
                visible: opacity > 0.01
                width: root.snapDotSize
                x: root.isHorizontal ? root.handleGap + (normalPos * root.availableTrackSize) - root.snapDotSize / 2 : (parent.width - root.snapDotSize) / 2
                y: root.isVertical ? root.handleGap + ((1 - normalPos) * root.availableTrackSize) - root.snapDotSize / 2 : (parent.height - root.snapDotSize) / 2
                z: 5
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
            }
        }
    }
    handle: StyledRect {
        id: handle

        color: ColorsService.m3Colors.m3Primary
        height: root.isHorizontal ? root.height : root.handleSize
        opacity: 1.0
        radius: Appearance.rounding.full
        width: root.isHorizontal ? root.handleSize : root.trackSize
        x: root.leftPadding + (root.isHorizontal ? root.handleGap + (root.visualPosition * root.availableTrackSize) - width / 2 : (root.availableWidth - width) / 2)
        y: root.topPadding + (root.isVertical ? root.handleGap + ((1 - root.invertedVisualPosition) * root.availableTrackSize) - height / 2 : (root.availableHeight - height) / 2)
        Behavior on height {
            enabled: root.animateChanges

            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Behavior on width {
            enabled: root.animateChanges

            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }

        FocusRing {
            active: root.enabled && root.visualFocus
            outerOffset: 2
            radius: Appearance.rounding.full
        }

        StateLayer {
            anchors.centerIn: parent
            color: handle.color
            height: root.isHorizontal ? parent.height + 8 : 24
            layerEnabled: root.enabled
            layerFocused: root.visualFocus
            layerHovered: root.hovered
            layerPressed: root.pressed
            radius: Appearance.rounding.full
            width: root.isHorizontal ? 24 : parent.width + 8
            z: -1
        }

        Item {
            id: valuePopupRoot

            height: valuePopupBubble.height + (root.isHorizontal ? caret.caretSize + 2 : 0)
            opacity: root.popupVisible ? 1.0 : 0.0
            scale: root.popupVisible ? 1.0 : 0.78
            transformOrigin: root.isHorizontal ? Item.Bottom : Item.Right
            visible: opacity > 0.01
            width: valuePopupBubble.width + (root.isVertical ? caret.caretSize + 2 : 0)
            x: root.isHorizontal ? (handle.width - valuePopupBubble.width) / 2 : -(valuePopupBubble.width + caret.caretSize + 2)
            y: root.isHorizontal ? -(valuePopupBubble.height + caret.caretSize + 2) : (handle.height - valuePopupBubble.height) / 2
            z: 20
            Behavior on opacity {
                enabled: root.animateChanges

                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on scale {
                enabled: root.animateChanges

                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }

            StyledRect {
                id: valuePopupBubble

                readonly property real horizontalPadding: 10
                readonly property real verticalPadding: 6

                color: ColorsService.m3Colors.m3InverseSurface
                height: valueLabel.implicitHeight + verticalPadding * 2
                radius: Appearance.rounding.small
                width: valueLabel.implicitWidth + horizontalPadding * 2
                x: 0
                y: 0

                StyledText {
                    id: valueLabel

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3InverseOnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: root.popupValueFormat(root.value) // qmllint disable
                }
            }

            ShaderEffect {
                id: caret

                readonly property int caretSize: 6

                property color        fillColor: ColorsService.m3Colors.m3InverseSurface
                property real         isHorizontal: root.isHorizontal ? 1.0 : 0.0
                property vector2d     resolution: Qt.vector2d(width, height)

                blending: true
                fragmentShader: Paths.projectRoot + "/Assets/shaders/triangleCaret.frag.qsb"
                height: root.isHorizontal ? caretSize : caretSize * 2
                width: root.isHorizontal ? caretSize * 2 : caretSize

                anchors {
                    horizontalCenter: root.isHorizontal ? valuePopupBubble.horizontalCenter : undefined
                    left: root.isVertical ? valuePopupBubble.right : undefined
                    top: root.isHorizontal ? valuePopupBubble.bottom : undefined
                    verticalCenter: root.isVertical ? valuePopupBubble.verticalCenter : undefined
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: root.pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: mouse => {
            if (root.isVertical) {
                let positionRatio = 1 - ((mouse.y - root.topPadding) / root.availableHeight);
                positionRatio     = Math.max(0, Math.min(1, positionRatio));
                let newValue      = root.from + (positionRatio * (root.to - root.from));
                if (root.stepSize > 0)
                    newValue = Math.round(newValue / root.stepSize) * root.stepSize;
                root.value = newValue;
            }
            mouse.accepted = false;
        }
    }
}
