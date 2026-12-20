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
    shape: MaterialShape.Square
    implicitHeight: 150
    implicitWidth: 150

    ColumnLayout {

        anchors {
            fill: parent
            margins: Appearance.margin.normal
        }

        RowLayout {
            Layout.alignment: Qt.AlignTop | Qt.AlignHCenter
            Layout.fillWidth: true

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Math.round(Appearance.fonts.size.large * 1.35)
                themedIcon: IconMap.rainy
                type: Icon.Material
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                text: qsTr("Precipitation")
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignCenter
            spacing: 0

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.extraLarge
                font.weight: Font.DemiBold
                text: WeatherService.precipitationDaily
            }

            StyledText {
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 5
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                text: "mm"
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignCenter
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.maximumWidth: 70
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                maximumLineCount: 2
                text: qsTr("Total rain for the day")
                wrapMode: Text.WordWrap
            }

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                themedIcon: IconMap.rainy
                type: Icon.Material
            }
        }
    }
}
