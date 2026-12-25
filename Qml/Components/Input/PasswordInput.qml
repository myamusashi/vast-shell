pragma ComponentBehavior: Bound

import QtQuick
import M3Shapes
import QtQml.Models

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property real      contentScale
    required property ListModel dotsModel
    required property bool      hasSelection
    required property int       horizontalMargin
    required property bool      isFocused
    required property bool      isUnlocked
    required property TextInput passwordInput
    required property int       selectionEnd
    required property int       selectionStart
    required property Item      toggleButton
    required property bool      unlockInProgress

    readonly property int       dotSize: Math.max(10, Math.round(20 * contentScale))
    readonly property int       dotSpacing: Math.max(2, Math.round(4 * contentScale))
    readonly property int       dotStep: dotSize + dotSpacing
    readonly property int       rightGap: toggleButton.width + Math.max(6, Math.round(Appearance.margin.normal * contentScale)) + horizontalMargin
    readonly property int       selectionHeight: Math.max(16, Math.round(28 * contentScale))
    readonly property var       shapeList: [MaterialShape.Clover4Leaf, MaterialShape.Arrow, MaterialShape.Pill, MaterialShape.SoftBurst, MaterialShape.Diamond, MaterialShape.ClamShell, MaterialShape.Pentagon]

    function                    scrollToCursor(): void {
        if (root.dotsModel.count > 0)
            dotsView.positionViewAtIndex(Math.min(root.passwordInput.cursorPosition, root.dotsModel.count - 1), ListView.Contain);
    }

    Item {
        clip: true
        implicitHeight: root.selectionHeight

        anchors {
            left: parent.left
            leftMargin: Math.max(4, root.horizontalMargin - Math.round(4 * root.contentScale))
            right: parent.right
            rightMargin: root.rightGap
            verticalCenter: parent.verticalCenter
        }

        Rectangle {
            id: passwordRectSelected

            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3Primary
            implicitHeight: root.selectionHeight
            implicitWidth: (root.selectionEnd - root.selectionStart) * root.dotStep + radius
            opacity: root.hasSelection ? 0.25 : 0.0
            radius: 2
            x: root.selectionStart * root.dotStep
            Behavior on implicitWidth {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on x {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }
    }

    ListView {
        id: dotsView

        clip: true
        implicitHeight: root.dotSize
        implicitWidth: Math.min(contentWidth, parent.width - root.rightGap - root.horizontalMargin)
        model: root.dotsModel
        orientation: ListView.Horizontal
        spacing: root.dotSpacing
        add: Transition {

            ParallelAnimation {

                EffectsAnim {
                    from: 0
                    property: "opacity"
                    speed: EffectsAnim.Fast
                    to: 1
                }

                SpatialAnim {
                    from: 0.45
                    property: "scale"
                    speed: SpatialAnim.Fast
                    to: 1
                }
            }
        }
        delegate: MaterialShape {
            id: shapeDelegate

            required property int   index

            readonly property color targetColor: root.unlockInProgress ? ColorsService.m3Colors.m3OnSurfaceVariant : (root.isUnlocked ? ColorsService.m3Colors.m3Green : ColorsService.m3Colors.m3Primary)

            animationDuration: Appearance.animations.durations.expressiveFastSpatial
            color: targetColor
            implicitHeight: root.dotSize
            implicitWidth: root.dotSize
            shape: root.isUnlocked ? MaterialShape.Circle : root.shapeList[index % root.shapeList.length]
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }
        displaced: Transition {

            SpatialAnim {
                properties: "x"
                speed: SpatialAnim.Fast
            }
        }
        Behavior on implicitWidth {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        remove: Transition {

            ParallelAnimation {

                EffectsAnim {
                    from: 1
                    property: "opacity"
                    speed: EffectsAnim.Fast
                    to: 0
                }

                SpatialAnim {
                    from: 1
                    property: "scale"
                    speed: SpatialAnim.Fast
                    to: 0.45
                }
            }
        }

        anchors {
            left: parent.left
            leftMargin: root.horizontalMargin
            right: parent.right
            rightMargin: root.rightGap
            verticalCenter: parent.verticalCenter
        }
    }

    Connections {

        function onCursorPositionChanged() {
            root.scrollToCursor();
        }

        function onTextChanged() {
            root.scrollToCursor();
        }

        target: root.passwordInput
    }

    Item {
        id: caretArea

        clip: true
        implicitHeight: root.selectionHeight

        anchors {
            left: parent.left
            leftMargin: root.horizontalMargin
            right: parent.right
            rightMargin: root.rightGap
            verticalCenter: parent.verticalCenter
        }

        Rectangle {
            id: dotsCaret

            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3Primary
            implicitHeight: root.dotSize
            implicitWidth: 2
            radius: 1
            visible: root.isFocused && !root.unlockInProgress && !root.hasSelection
            x: root.passwordInput.cursorPosition * root.dotStep - dotsView.contentX
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: dotsCaret.visible

                NAnim {
                    duration: 0
                    to: 1
                }

                PauseAnimation {
                    duration: 530
                }

                NAnim {
                    duration: 0
                    to: 0
                }

                PauseAnimation {
                    duration: 530
                }
            }
            Behavior on x {
                SpatialAnim {
                    duration: 120
                    speed: SpatialAnim.Fast
                }
            }
            onVisibleChanged: {
                if (visible)
                    opacity = 1;
            }
        }
    }
}
