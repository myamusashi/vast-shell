pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property real      barHeight
    required property real      horizontalPadding
    required property Component leftContent
    required property Component middleContent
    required property Component rightContent

    readonly property real      contentWidth: barRow.width

    clip: true
    height: root.barHeight
    implicitHeight: root.barHeight
    implicitWidth: Math.ceil(barRow.width + root.horizontalPadding * 2)

    Row {
        id: barRow

        height: root.barHeight
        spacing: Appearance.spacing.small
        x: root.horizontalPadding
        y: 0

        Loader {
            anchors.verticalCenter: parent.verticalCenter
            asynchronous: false
            sourceComponent: root.leftContent
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
            height: Math.max(10, Math.round(root.barHeight * 0.45))
            width: 1
        }

        Loader {
            anchors.verticalCenter: parent.verticalCenter
            asynchronous: false
            sourceComponent: root.middleContent
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
            height: Math.max(10, Math.round(root.barHeight * 0.45))
            width: 1
        }

        Loader {
            anchors.verticalCenter: parent.verticalCenter
            asynchronous: false
            sourceComponent: root.rightContent
        }
    }
}
