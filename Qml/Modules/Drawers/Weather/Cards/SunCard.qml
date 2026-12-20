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
    id: canvas

    property real sunriseProgress: CelestialProgress.progressBetween(WeatherService.sunRise, WeatherService.sunSet)

    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Square
    implicitHeight: 150
    implicitWidth: 150

    ClippingWrapperRectangle {
        anchors.fill: parent
        bottomLeftRadius: Math.round(Appearance.rounding.large * 1.23)
        bottomRightRadius: bottomLeftRadius
        color: "transparent"

        SunArcShape {}
    }

    RowLayout {
        implicitWidth: parent.width

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 5
        }

        Icon {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large * 1.5
            font.variableAxes: {
                "FILL": 10,
                "opsz": fontInfo.pixelSize,
                "wght": fontInfo.weight
            }
            themedIcon: IconMap.wbTwilight
            type: Icon.Material
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            text: qsTr("Sun")
        }
    }

    Item {
        clip: true
        implicitHeight: contentLayout.implicitHeight

        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        ColumnLayout {
            id: contentLayout

            spacing: 1

            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }

            StyledRect {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OutlineVariant
                implicitHeight: 1
            }

            StyledRect {
                Layout.fillWidth: true
                bottomLeftRadius: Appearance.rounding.full
                bottomRightRadius: bottomLeftRadius
                color: Qt.alpha(ColorsService.m3Colors.m3Surface, 0.5)
                implicitHeight: 60
                radius: 0

                ColumnLayout {
                    anchors.centerIn: parent
                    anchors.margins: 0
                    spacing: 0

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Appearance.spacing.small

                        Icon {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: IconMap.verticalAlignTop
                            type: Icon.Material
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            text: FormatTimeUtils.convertTo12Hour(WeatherService.sunRise)
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Appearance.spacing.small

                        Icon {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: IconMap.verticalAlignBottom
                            type: Icon.Material
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            text: FormatTimeUtils.convertTo12Hour(WeatherService.sunSet)
                        }
                    }
                }
            }
        }
    }

    component SunArcShape: ShaderEffect {
        id: sunShape

        property color    bodyColor: sunColor
        property real     bodySize: sunSize
        property color    hillColor: ColorsService.m3Colors.m3Primary
        property real     progress: canvas.sunriseProgress
        property vector2d resolution: Qt.vector2d(width, height)
        property color    sunColor: ColorsService.m3Colors.m3Yellow
        property real     sunSize: 20

        anchors.fill: parent
        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/celestialArc.frag.qsb"
    }
}
