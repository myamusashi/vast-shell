pragma ComponentBehavior: Bound

import QtQuick

import qs.Services.Theme

Item {
    id: segmentedBar

    readonly property real appsRatio: total > 0 ? Math.max(0, Math.min(1, appsValue / total)) : 0
    readonly property real systemPlusAppsRatio: total > 0 ? Math.max(0, Math.min(1, (systemValue + appsValue) / total)) : 0
    readonly property real total: freeValue + systemValue + appsValue

    property real          appsValue: 0
    property real          freeValue: 0
    property real          systemValue: 0

    implicitHeight: 14

    Rectangle {
        anchors.fill: parent
        color: ColorsService.m3Colors.m3SurfaceContainerHighest
        radius: height / 2
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.top: parent.top
        color: ColorsService.m3Colors.m3Tertiary
        radius: height / 2
        width: Math.round(parent.width * segmentedBar.systemPlusAppsRatio)
        z: 1
        Behavior on width {
            SpringAnimation {
                damping: 0.6
                epsilon: 0.5
                spring: 2.5
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.top: parent.top
        color: ColorsService.m3Colors.m3Primary
        radius: height / 2
        width: Math.round(parent.width * segmentedBar.appsRatio)
        z: 2
        Behavior on width {
            SpringAnimation {
                damping: 0.6
                epsilon: 0.5
                spring: 2.5
            }
        }
    }
}
