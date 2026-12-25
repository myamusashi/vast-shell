pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property real contentImplicitHeight: itemColumn.implicitHeight
    readonly property real minWidth: Math.max(64, Math.round(112 * menuScale))

    default property alias content: itemColumn.data
    property int           elevationLevel: vibrant ? 3 : 2
    property real          maxHeight: Math.round(336 * menuScale)
    property real          maxWidth: 280
    property real          menuScale: 1.0
    property bool          showScrollBar: false
    property bool          vibrant: false

    implicitHeight: Math.min(maxHeight, itemColumn.implicitHeight)
    implicitWidth: Math.max(minWidth, Math.min(maxWidth, itemColumn.implicitWidth))

    Elevation {
        anchors.fill: surfaceBg
        level: root.elevationLevel
        radius: surfaceBg.radius
    }

    WrapperRectangle {
        id: surfaceBg

        anchors.fill: parent
        clip: true
        color: root.vibrant ? ColorsService.m3Colors.m3TertiaryContainer : ColorsService.m3Colors.m3SurfaceContainer
        radius: Math.max(6, Math.round(Appearance.rounding.largeToken * root.menuScale))
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }

        Flickable {
            id: itemFlickable

            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: itemColumn.implicitHeight
            contentWidth: width
            interactive: contentHeight > height
            pressDelay: 0
            ScrollBar.vertical: ScrollBar {
                policy: root.showScrollBar ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                visible: root.showScrollBar
                contentItem: StyledRect {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
                    implicitWidth: 4
                    radius: 2
                }
            }

            Column {
                id: itemColumn

                padding: Math.max(2, Math.round(Appearance.padding.smaller * root.menuScale))
                width: parent.width
            }
        }
    }
}
