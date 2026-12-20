pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Core.Configs
import qs.Components.Base
import qs.Services.Theme
import qs.Services.Weather
import qs.Core.Utils

StyledRect {
    color: ColorsService.m3Colors.m3SurfaceContainer
    implicitHeight: content.height

    ColumnLayout {
        id: content

        readonly property var    dayNames: [qsTr("Sun"), qsTr("Mon"), qsTr("Tue"), qsTr("Wed"), qsTr("Thu"), qsTr("Fri"), qsTr("Sat")]
        readonly property string todayDateString: new Date().toDateString()

        width: parent.width
        spacing: Appearance.spacing.small
        visible: WeatherService.dailyForecast && WeatherService.dailyForecast.length > 0

        RowLayout {
            Layout.alignment: Qt.AlignLeft | Qt.AlignTop
            Layout.leftMargin: 20
            Layout.topMargin: 20
            spacing: Appearance.rounding.small

            Icon {
                color: ColorsService.m3Colors.m3Primary
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.calendarMonth
                type: Icon.Material
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.Bold
                text: qsTr("Daily Forecast")
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: 220
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: dailyRow.height
            contentWidth: dailyRow.width
            flickableDirection: Flickable.HorizontalFlick

            RowLayout {
                id: dailyRow

                spacing: 6

                Repeater {
                    delegate: WrapperRectangle {
                        id: delegate

                        required property var modelData

                        Layout.bottomMargin: 10
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        color: Qt.alpha(ColorsService.m3Colors.m3Surface, 0.3)
                        contentInsideBorder: true
                        extraMargin: 10
                        implicitHeight: 210
                        implicitWidth: 60
                        radius: Appearance.rounding.full

                        ColumnLayout {
                            spacing: Appearance.rounding.small

                            ColumnLayout {
                                Layout.alignment: Qt.AlignCenter
                                Layout.margins: 0
                                spacing: 0

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurface
                                    font.pixelSize: Appearance.fonts.size.normal
                                    font.weight: Font.Bold
                                    text: (parseInt(delegate.modelData.maxTemp) || 0) + "°"
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurface
                                    font.pixelSize: Appearance.fonts.size.normal
                                    text: (parseInt(delegate.modelData.minTemp) || 0) + "°"
                                }
                            }

                            Icon {
                                Layout.alignment: Qt.AlignHCenter
                                color: ColorsService.m3Colors.m3Primary
                                font.pixelSize: Appearance.fonts.size.extraLarge
                                icon: delegate.modelData.weatherIcon
                                type: Icon.Weather
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignCenter
                                color: ColorsService.m3Colors.m3Primary
                                font.pixelSize: Appearance.fonts.size.small
                                font.weight: Font.Bold
                                text: (parseInt(delegate.modelData.humidity) || 0) + "%"
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignCenter
                                Layout.fillWidth: true
                                Layout.maximumWidth: parent.width
                                color: ColorsService.m3Colors.m3OnSurface
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.medium
                                font.weight: Font.Bold
                                horizontalAlignment: Text.AlignHCenter
                                maximumLineCount: 2
                                text: {
                                    const date = delegate.modelData.date || "";
                                    if (!date)
                                        return "";
                                    const forecastDate = new Date(date);
                                    if (forecastDate.toDateString() === content.todayDateString)
                                        return qsTr("Today");
                                    return content.dayNames[forecastDate.getDay()] || "";
                                }
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignCenter
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.medium
                                text: delegate.modelData.dateFormatted || delegate.modelData.date || ""
                            }
                        }
                    }
                    model: ScriptModel {
                        objectProp: "date"
                        values: WeatherService.dailyForecast
                    }
                }
            }
        }
    }
}
