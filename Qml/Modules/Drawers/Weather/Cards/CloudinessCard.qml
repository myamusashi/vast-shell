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

    MaterialShape {
        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3Primary
        implicitHeight: Math.round(Math.min(parent.width, parent.height) * 0.9)
        implicitWidth: Math.round(Math.min(parent.width, parent.height) * 0.9)
        opacity: 0.6
        shape: MaterialShape.Cookie6Sided
    }

    RowLayout {

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 20
        }

        Icon {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large * 1.5
            font.variableAxes: {
                "FILL": 10,
                "opsz": fontInfo.pixelSize,
                "wght": fontInfo.weight
            }
            themedIcon: IconMap.cloud
            type: Icon.Material
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Cloudiness")
        }
    }

    StyledText {
        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.extraLarge
        text: WeatherService.cloudCover
    }

    StyledText {
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.large
        text: "%"

        anchors {
            bottom: parent.bottom
            bottomMargin: 20
            horizontalCenter: parent.horizontalCenter
        }
    }
}
