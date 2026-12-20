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
    id: canvas

    readonly property int  currentCategory: WeatherService.uvCategoryIndex(uvIndex)
    readonly property real indicatorDistance: Math.min(width, height) * 0.38

    property var           uvColors: [ColorsService.m3Colors.m3Green, ColorsService.m3Colors.m3Yellow, ColorsService.m3Colors.m3Orange, ColorsService.m3Colors.m3Red, ColorsService.m3Colors.m3Purple]
    property int           uvIndex: WeatherService.uvIndex

    implicitHeight: 150
    implicitWidth: 150
    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Cookie12Sided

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
            themedIcon: IconMap.sunny
            type: Icon.Material
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("UV index")
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.normal

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large * 1.5
            font.weight: Font.Bold
            text: canvas.uvIndex
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            text: WeatherService.uvCategoryLabel(canvas.uvIndex)
        }
    }

    Item {
        anchors.fill: parent

        Repeater {
            model: 5

            StyledRect {
                id: indicator

                required property int  index

                readonly property real angle: 150 - (index * 30)

                color: index === canvas.currentCategory ? canvas.uvColors[index] : Qt.alpha(canvas.uvColors[index], 0.3)
                height: 18
                radius: Appearance.rounding.normal
                width: 18
                x: Math.round(parent.width / 2 + Math.cos(angle * Math.PI / 180) * canvas.indicatorDistance - width / 2)
                y: Math.round(parent.height / 2 + Math.sin(angle * Math.PI / 180) * canvas.indicatorDistance - height / 2)
            }
        }
    }
}
