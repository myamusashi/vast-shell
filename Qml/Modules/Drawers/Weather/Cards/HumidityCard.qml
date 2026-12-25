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
        radius: Math.round(shape.width * 0.30)

        Wave {
            fillPercentage: WeatherService.humidity
        }
    }

    ColumnLayout {

        anchors {
            bottomMargin: 14
            fill: parent
            leftMargin: 12
            rightMargin: 12
            topMargin: 12
        }

        spacing: 2
        z: 2

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Appearance.spacing.small * 0.5

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Math.round(Appearance.fonts.size.large * 1.25)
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

        Item {
            Layout.fillHeight: true
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: Math.max(24, Math.min(Math.round(shape.height * 0.27), Math.round(Appearance.fonts.size.extraLarge * 1.3)))
            font.weight: Font.Bold
            text: WeatherService.humidity + "%"
        }

        Item {
            Layout.fillHeight: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Appearance.spacing.small

            MaterialShape {
                Layout.alignment: Qt.AlignVCenter
                animationDuration: 0
                color: ColorsService.m3Colors.m3Primary
                implicitHeight: 26
                implicitWidth: 26
                shape: MaterialShape.Circle

                StyledText {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3Surface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.DemiBold
                    text: WeatherService.dewPoint.toFixed(0) + "°"
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: qsTr("Dew point")
            }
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
