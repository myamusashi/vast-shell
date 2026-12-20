pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Services.Theme
import qs.Services.Weather

MaterialShape {
    id: shape

    animationDuration: 0
    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Square
    implicitHeight: 150
    implicitWidth: 150

    ClippingWrapperRectangle {
        anchors.fill: shape
        color: "transparent"
        radius: Appearance.rounding.large * 1.8

        Wave {
            fillPercentage: WeatherService.humidity
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.normal
        z: 2

        RowLayout {
            Layout.alignment: Qt.AlignTop | Qt.AlignCenter
            Layout.fillWidth: true
            Layout.topMargin: 5
            spacing: 0

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large * 1.5
                themedIcon: IconMap.waterDrop
                type: Icon.Material
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.Bold
                text: qsTr("Humidity")
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignCenter
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: Appearance.fonts.size.extraLarge * 1.5
            font.weight: Font.Bold
            text: WeatherService.humidity + "%"
        }

        RowLayout {
            Layout.alignment: Qt.AlignBottom | Qt.AlignCenter
            Layout.bottomMargin: 30
            Layout.fillWidth: true
            implicitHeight: 30
            implicitWidth: 30
            spacing: Appearance.spacing.small

            MaterialShape {
                animationDuration: 0
                color: ColorsService.m3Colors.m3Primary
                implicitHeight: 30
                implicitWidth: 30
                shape: MaterialShape.Circle

                StyledText {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3Surface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: WeatherService.dewPoint.toFixed(0) + "°"
                }
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("Dew point")
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }

    component Wave: ShaderEffect {
        id: waveShape

        property real     amplitude: 3
        property real     fillPercentage: 0
        property vector2d resolution: Qt.vector2d(width, height)
        property color    waveColor: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.4)
        property real     wavelength: width / 5

        anchors.fill: parent
        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/waveFill.frag.qsb"
    }
}
