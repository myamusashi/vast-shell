pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes

import qs.Core.Configs
import qs.Components.Base
import qs.Services.Theme
import qs.Services.Weather
import qs.Core.Utils

MaterialShape {
    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Circle
    implicitHeight: 150
    implicitWidth: 150

    Cookie {

        ColumnLayout {
            z: 99

            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: 20
            }

            RowLayout {
                Layout.alignment: Qt.AlignTop | Qt.AlignHCenter

                Icon {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large * 1.5
                    themedIcon: IconMap.visibility
                    type: Icon.Material
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: qsTr("Visibility")
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.extraLarge
                text: WeatherService.visibility.toFixed(0)
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                text: "Km"
            }
        }
    }

    component Cookie: Item {
        readonly property int shapeSize: parent ? Math.round(Math.min(parent.width, parent.height) * 0.9) : 135

        anchors.centerIn: parent
        implicitHeight: shapeSize
        implicitWidth: shapeSize

        MaterialShape {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3Primary
            implicitHeight: parent.shapeSize
            implicitWidth: parent.shapeSize
            opacity: 0.5
            shape: MaterialShape.Cookie12Sided
            z: 3
        }

        MaterialShape {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3Primary
            implicitHeight: parent.shapeSize
            implicitWidth: parent.shapeSize
            opacity: 0.3
            rotation: 7
            shape: MaterialShape.Cookie12Sided
            z: 2
        }

        MaterialShape {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3Primary
            implicitHeight: parent.shapeSize
            implicitWidth: parent.shapeSize
            opacity: 0.2
            rotation: 10
            shape: MaterialShape.Cookie12Sided
            z: 1
        }
    }
}
