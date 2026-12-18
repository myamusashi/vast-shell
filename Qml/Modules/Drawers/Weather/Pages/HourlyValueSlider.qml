pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import M3Shapes

import qs.Core.Configs
import qs.Components.Base
import qs.Services.Theme

Slider {
    id: root

    property color  handleColor: ColorsService.m3Colors.m3OnPrimary
    property string handleIcon: ""
    property string handleText: Math.round(root.value).toString()
    property color  handleTextColor: ColorsService.m3Colors.m3Primary
    property color  trackColor: ColorsService.m3Colors.m3Primary
    property color  trackColorInactive: ColorsService.m3Colors.m3Surface
    property real   trackWidth: implicitWidth

    enabled: false
    hoverEnabled: false
    implicitHeight: 150
    orientation: Qt.Vertical
    background: Item {
        anchors.fill: parent

        Rectangle {
            color: root.trackColorInactive
            implicitHeight: root.availableHeight
            implicitWidth: Math.round(root.trackWidth / 2)
            radius: Math.round(root.trackWidth / 2)
            x: Math.round(root.leftPadding + (root.availableWidth - width) / 2)
            y: root.topPadding
        }

        Rectangle {
            readonly property real minActiveHeight: handleShape.height + Appearance.margin.small * 2

            anchors.bottom: parent.bottom
            color: root.trackColor
            implicitHeight: Math.round(Math.min(root.availableHeight, minActiveHeight + Math.max(0, root.availableHeight - minActiveHeight) * root.position))
            implicitWidth: Math.round(root.trackWidth * 1.2)
            radius: Math.round(root.trackWidth / 2)
            x: Math.round(root.leftPadding + (root.availableWidth - width) / 2)

            MaterialShape {
                id: handleShape

                color: root.handleColor
                implicitHeight: 35
                implicitWidth: 35
                shape: MaterialShape.Cookie9Sided

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: Appearance.margin.small
                }

                StyledText {
                    anchors.centerIn: parent
                    color: root.handleTextColor
                    font.bold: true
                    font.pixelSize: Appearance.fonts.size.medium
                    text: root.handleText
                    visible: root.handleIcon === ""
                }

                Icon {
                    anchors.centerIn: parent
                    color: root.handleTextColor
                    font.bold: true
                    font.pixelSize: Appearance.fonts.size.large
                    icon: root.handleIcon
                    type: Icon.Material
                    visible: root.handleIcon !== ""
                }
            }
        }
    }
    handle: Item {}
}
