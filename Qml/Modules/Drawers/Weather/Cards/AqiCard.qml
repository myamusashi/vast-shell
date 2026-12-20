pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes

import qs.Core.Configs
import qs.Components.Base
import qs.Modules.Drawers.Weather
import qs.Services.Theme
import qs.Services.Weather
import qs.Core.Utils

MaterialShape {
    id: canvas

    property int aqi: WeatherService.usAQI

    color: ColorsService.m3Colors.m3SurfaceContainer
    shape: MaterialShape.Square
    implicitHeight: 150
    implicitWidth: 150

    ColumnLayout {
        spacing: Appearance.spacing.small

        anchors {
            bottomMargin: 20
            fill: parent
            leftMargin: 20
            rightMargin: 20
            topMargin: 20
        }

        RowLayout {
            Layout.alignment: Qt.AlignLeft

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large * 1.5
                font.weight: Font.DemiBold
                themedIcon: IconMap.waves
                type: Icon.Material
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                text: qsTr("AQI")
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignRight
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.extraLarge
            font.weight: Font.Bold
            text: canvas.aqi
        }

        Item {
            Layout.fillHeight: true
        }

        AqiGradientBar {
            Layout.bottomMargin: 8
            Layout.fillWidth: true
            Layout.preferredHeight: 3
            bounds: AqiScale.usaBounds
            maxValue: 500
            value: canvas.aqi
        }

        StyledText {
            Layout.alignment: Qt.AlignRight
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignRight
            text: AqiScale.categoryFor(canvas.aqi).label
        }
    }
}
