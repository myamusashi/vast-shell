pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Utils
import qs.Services.Theme

Rectangle {
    id: root

    property alias source: cover.source

    border.color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.32)
    border.width: 1
    color: ColorsService.m3Colors.m3InverseSurface
    implicitHeight: 22
    implicitWidth: implicitHeight
    radius: width / 2

    Rectangle {
        anchors.centerIn: parent
        border.color: Qt.alpha(ColorsService.m3Colors.m3InverseOnSurface, 0.38)
        border.width: 1
        color: "transparent"
        height: width
        radius: width / 2
        width: parent.width - 8
    }

    ClippingRectangle {
        anchors.centerIn: parent
        color: "transparent"
        height: width
        radius: width / 2
        visible: cover.status === Image.Ready
        width: Math.round(parent.width * 0.56)

        Image {
            id: cover

            anchors.fill: parent
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(72, 72)
        }

        Rectangle {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3InverseSurface
            height: width
            radius: width / 2
            width: 4
        }
    }

    Icon {
        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3InverseOnSurface
        font.pixelSize: 14
        themedIcon: IconMap.musicNote
        visible: cover.status !== Image.Ready
    }
}
