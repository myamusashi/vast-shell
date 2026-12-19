pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Core.Configs
import qs.Components.Base.DrawerComponents

WrapperItem {
    id: root

    required property ScreenBorder border

    readonly property bool         pointerHovered: rootHoverHandler.hovered || (barLoader.item ? barLoader.item.dragHovered : false) // qmllint disable missing-property

    property real                  barHeight: border.barHeight
    property bool                  open: false

    clip: true
    height: Math.round(border.topThickness)
    leftMargin: Appearance.margin.small
    rightMargin: Appearance.margin.small

    anchors {
        left: parent.left
        right: parent.right
        top: parent.top
    }

    HoverHandler {
        id: rootHoverHandler

        enabled: !Configs.bar.compactNotch && (root.open || root.height > 0)
    }

    Loader {
        id: barLoader

        active: (root.open || root.height > (root.border.enableOuterBorder ? root.border.outerBorderSize : 0)) && !Configs.bar.compactNotch
        asynchronous: false
        height: root.barHeight
        sourceComponent: Item {
            id: barContent

            readonly property bool dragHovered: barDropArea.containsDrag

            anchors.fill: parent

            DropArea {
                id: barDropArea

                anchors.fill: parent
                enabled: !Configs.bar.compactNotch && (root.open || root.height > 0)
                z: -1
            }

            Item {
                id: leftClip

                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }

                clip: true
                height: parent.height
                width: Math.max(0, middleSection.x - Appearance.spacing.small)

                Left {

                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }

                    implicitHeight: parent.height
                    monitor: root.border.window
                    screenBorder: root.border
                    spacing: Appearance.spacing.small
                }
            }

            Middle {
                id: middleSection

                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: parent.height
                monitor: root.border.window
                screenBorder: root.border
                spacing: Appearance.spacing.small
                x: Math.round((parent.width - width) / 2)
            }

            Item {
                id: rightClip

                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                clip: true
                height: parent.height
                width: Math.max(0, parent.width - (middleSection.x + middleSection.width) - Appearance.spacing.small)

                Right {

                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }

                    implicitHeight: parent.height
                    layoutDirection: Qt.RightToLeft
                    monitor: root.border.window
                    screenBorder: root.border
                    spacing: Appearance.spacing.small
                }
            }
        }
    }
}
