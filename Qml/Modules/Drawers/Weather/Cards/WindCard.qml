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

    MaterialShape {
        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3Primary
        implicitHeight: Math.round(Math.min(parent.width, parent.height) * 0.9)
        implicitWidth: Math.round(Math.min(parent.width, parent.height) * 0.9)
        opacity: 0.5
        rotation: Math.round(WeatherService.windDirectionDegrees / 22.5) * 22.5
        shape: MaterialShape.Arrow
        Behavior on rotation {
            NAnim {}
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 20

        RowLayout {
            Layout.alignment: Qt.AlignTop | Qt.AlignHCenter

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large * 1.5
                font.variableAxes: {
                    "FILL": 10,
                    "opsz": fontInfo.pixelSize,
                    "wght": fontInfo.weight
                }
                themedIcon: IconMap.explore
                type: Icon.Material
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("Wind")
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.extraLarge
            font.weight: Font.Bold
            text: WeatherService.windDirection
        }

        StyledText {
            Layout.alignment: Qt.AlignBottom | Qt.AlignHCenter
            Layout.bottomMargin: 20
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            text: WeatherService.windSpeed + " Km/h"
        }
    }
}
