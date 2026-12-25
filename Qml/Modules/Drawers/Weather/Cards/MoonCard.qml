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

    property real moonriseProgress: CelestialProgress.progressBetween(WeatherService.moonRise, WeatherService.moonSet)

    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Square
    implicitHeight: 150
    implicitWidth: 150

    ClippingWrapperRectangle {
        anchors.fill: parent
        color: "transparent"
        radius: Math.round(canvas.width * 0.30)

        MoonArcShape {}
    }

    RowLayout {
        spacing: Appearance.spacing.small

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 12
        }

        Icon {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Math.round(Appearance.fonts.size.large * 1.25)
            themedIcon: IconMap.bedtime
            type: Icon.Material
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: qsTr("Moon")
        }
    }

    ClippingRectangle {
        color: "transparent"
        radius: Math.round(canvas.width * 0.30)
        anchors.fill: parent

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
                color: Qt.alpha(ColorsService.m3Colors.m3Surface, 0.5)
                implicitHeight: 54
                radius: 0

                ColumnLayout {
                    anchors.centerIn: parent
                    anchors.margins: 0
                    spacing: 0

                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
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
                            text: FormatTimeUtils.convertTo12Hour(WeatherService.moonRise)
                        }
                    }

                    Item {
                        Layout.alignment: Qt.AlignVCenter
                        implicitHeight: childrenRect.height
                        implicitWidth: childrenRect.width

                        Icon {
                            id: moonsetIcon

                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: IconMap.verticalAlignBottom
                            type: Icon.Material
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            text: FormatTimeUtils.convertTo12Hour(WeatherService.moonSet)

                            anchors {
                                left: moonsetIcon.right
                                leftMargin: 4
                                verticalCenter: moonsetIcon.verticalCenter
                            }
                        }
                    }
                }
            }
        }
    }

    component MoonArcShape: ShaderEffect {
        id: moonShape

        property color    bodyColor: moonColor
        property real     bodySize: moonSize
        property color    hillColor: ColorsService.m3Colors.m3Primary
        property color    moonColor: ColorsService.m3Colors.m3OnSurface
        property real     moonSize: 20
        property real     progress: canvas.moonriseProgress
        property vector2d resolution: Qt.vector2d(width, height)

        anchors.fill: parent
        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/celestialArc.frag.qsb"
    }
}
