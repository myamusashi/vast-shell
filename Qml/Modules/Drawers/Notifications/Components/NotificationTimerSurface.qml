pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property real clampedProgress: Math.max(0, Math.min(1, root.progress))

    property real          cardRadius: Appearance.rounding.normal
    default property alias contentData: bodyContainer.data
    property bool          critical: false
    property bool          paused: false
    property real          progress: 1.0
    property bool          showTimer: false

    implicitHeight: bodyContainer.implicitHeight
    implicitWidth: bodyContainer.implicitWidth

    ClippingRectangle {
        id: cardClip

        anchors.fill: parent
        color: root.critical ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SurfaceContainer
        radius: root.cardRadius

        Rectangle {
            id: timerWash

            color: {
                if (root.critical)
                    return Qt.alpha(ColorsService.m3Colors.m3Error, root.paused ? 0.08 : 0.14);
                return Qt.alpha(ColorsService.m3Colors.m3OnSurface, root.paused ? 0.045 : 0.085);
            }
            visible: root.showTimer && root.clampedProgress > 0
            width: parent.width * root.clampedProgress
            z: 0
            Behavior on color {
                CAnim {
                    duration: Appearance.animations.durations.small
                }
            }

            anchors {
                bottom: parent.bottom
                left: parent.left
                top: parent.top
            }

            Rectangle {
                color: {
                    if (root.critical)
                        return Qt.alpha(ColorsService.m3Colors.m3Error, root.paused ? 0.12 : 0.22);
                    return Qt.alpha(ColorsService.m3Colors.m3OnSurface, root.paused ? 0.05 : 0.12);
                }
                visible: root.clampedProgress > 0.01 && root.clampedProgress < 0.995
                width: 1

                anchors {
                    bottom: parent.bottom
                    right: parent.right
                    top: parent.top
                }
            }
        }

        Item {
            id: bodyContainer

            anchors.fill: parent
            implicitHeight: childrenRect.height
            implicitWidth: childrenRect.width
            z: 1
        }

        Item {
            id: bottomAccent

            height: 2
            visible: root.showTimer
            z: 2

            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.25)
            }

            Rectangle {
                color: {
                    if (root.paused)
                        return ColorsService.m3Colors.m3Outline;
                    return root.critical ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary;
                }
                width: parent.width * root.clampedProgress
                Behavior on color {
                    CAnim {
                        duration: Appearance.animations.durations.small
                    }
                }

                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    top: parent.top
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: root.cardRadius
        z: 3

        border {
            color: root.critical ? ColorsService.m3Colors.m3Error : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.35)
            width: 1
        }
    }
}
