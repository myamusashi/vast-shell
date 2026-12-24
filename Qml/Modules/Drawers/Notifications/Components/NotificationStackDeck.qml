pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property bool showFirstLayer: !root.expanded && root.stackCount >= 2
    readonly property bool showSecondLayer: !root.expanded && root.stackCount >= 3

    property bool          critical: false
    property real          deckOffset: showSecondLayer ? 10 : (showFirstLayer ? 5 : 0)
    property bool          expanded: false
    property real          frontCardHeight: 0
    property int           stackCount: 1

    Behavior on deckOffset {
        NAnim {
            duration: Appearance.animations.durations.small
            easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
        }
    }

    StyledRect {
        id: secondLayer

        color: root.critical ? Qt.alpha(ColorsService.m3Colors.m3ErrorContainer, 0.55) : Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.6)
        height: 16
        opacity: root.showSecondLayer ? 1 : 0
        radius: Math.max(8, Appearance.rounding.normal - 4)
        visible: opacity > 0.01
        y: Math.max(0, root.frontCardHeight - 6)
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }

        border {
            color: root.critical ? Qt.alpha(ColorsService.m3Colors.m3Error, 0.3) : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.25)
            width: 1
        }

        anchors {
            left: parent.left
            leftMargin: 20
            right: parent.right
            rightMargin: 20
        }
    }

    StyledRect {
        id: firstLayer

        color: root.critical ? Qt.alpha(ColorsService.m3Colors.m3ErrorContainer, 0.8) : Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.88)
        height: 16
        opacity: root.showFirstLayer ? 1 : 0
        radius: Math.max(10, Appearance.rounding.normal - 2)
        visible: opacity > 0.01
        y: Math.max(0, root.frontCardHeight - 11)
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }

        border {
            color: root.critical ? Qt.alpha(ColorsService.m3Colors.m3Error, 0.45) : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.35)
            width: 1
        }

        anchors {
            left: parent.left
            leftMargin: 10
            right: parent.right
            rightMargin: 10
        }
    }
}
