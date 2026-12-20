pragma ComponentBehavior: Bound

import QtQuick

import qs.Services.Theme

Item {
    id: usageBar

    readonly property real clampedRatio: Math.max(0, Math.min(1, ratio))

    property int           barHeight: 12
    property color         fillColor: ColorsService.m3Colors.m3Green
    property real          ratio: 0
    property color         trackColor: Qt.alpha(fillColor, 0.2)

    implicitHeight: barHeight

    Rectangle {
        anchors.fill: parent
        color: usageBar.trackColor
        radius: height / 2
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.top: parent.top
        color: usageBar.fillColor
        radius: height / 2
        width: Math.round(parent.width * usageBar.clampedRatio)
        Behavior on width {
            SpringAnimation {
                damping: 0.6
                epsilon: 0.5
                spring: 2.5
            }
        }
    }
}
