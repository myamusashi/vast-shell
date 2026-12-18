pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Weather

ColumnLayout {
    Layout.fillWidth: true

    RowLayout {
        Layout.fillHeight: false
        spacing: Appearance.spacing.normal

        Icon {
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 1.2)
            icon: WeatherService.weatherIcon
            type: Icon.Weather
        }

        ColumnLayout {
            Layout.fillWidth: true

            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.larger
                    font.weight: Font.DemiBold
                    text: `${WeatherService.temperature}°`
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3Secondary
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    text: `${WeatherService.temperatureMax}° / ${WeatherService.temperatureMin}°`
                }
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                text: WeatherService.weatherCondition
            }
        }
    }

    ConnectedButtonGrid {
        id: statsGrid

        readonly property int  currentMinutes: CelestialProgress.nowMinutes
        readonly property bool isSunriseDone: currentMinutes >= CelestialProgress.minutesOf(WeatherService.sunRise)
        readonly property bool isSunsetDone: currentMinutes >= CelestialProgress.minutesOf(WeatherService.sunSet)
        readonly property bool showSunset: isSunriseDone && !isSunsetDone

        columns: width > 0 && width < 240 ? 2 : 3
        interactive: false
        model: [
            {
                icon: WeatherIcon.windy,
                label: `${WeatherService.usAQI} AQI`,
                tooltip: qsTr("US Air Quality Index: %1").arg(WeatherService.usAQI)
            },
            {
                icon: WeatherIcon.humidity,
                label: `${WeatherService.humidity}%`,
                tooltip: qsTr("Humidity: %1%").arg(WeatherService.humidity)
            },
            {
                icon: WeatherIcon.hot,
                label: `${WeatherService.uvIndex} UVI`,
                tooltip: qsTr("UV Index: %1").arg(WeatherService.uvIndex)
            },
            {
                icon: WeatherIcon.thermometer,
                label: qsTr("Feels like %1°").arg(WeatherService.feelsLike),
                tooltip: qsTr("Feels like %1°").arg(WeatherService.feelsLike)
            },
            {
                icon: WeatherIcon.raindrops,
                label: `${WeatherService.precipitationDaily} mm`,
                tooltip: qsTr("Daily precipitation: %1 mm").arg(WeatherService.precipitationDaily)
            },
            {
                icon: showSunset ? WeatherIcon.sunset : WeatherIcon.sunrise,
                iconColor: showSunset ? ColorsService.m3Colors.m3Orange : ColorsService.m3Colors.m3Yellow,
                label: showSunset ? WeatherService.sunSet : WeatherService.sunRise,
                tooltip: showSunset ? qsTr("Sunset at %1").arg(WeatherService.sunSet) : qsTr("Sunrise at %1").arg(WeatherService.sunRise)
            }
        ]
    }

    Rectangle {
        Layout.fillHeight: true
        Layout.fillWidth: true
        color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.1)
        radius: Appearance.rounding.normal

        ListView {
            id: hourlyListView

            readonly property real cardHeight: Math.max(100, Math.min(height - 8, 124))
            readonly property real topSpaceRatio: 0.5

            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 140
            clip: true
            leftMargin: Math.round(Math.max(0, (width - contentWidth) / 2))
            orientation: ListView.Horizontal
            spacing: 8
            topMargin: Math.round(Math.max(0, (height - cardHeight) * topSpaceRatio))
            delegate: StyledRect {
                id: forecastCard

                required property var    modelData

                readonly property string clockTime: {
                    const rawTime = modelData.time || "";
                    return FormatTimeUtils.convertTo12HourCompact(rawTime.split(" ")[1] || rawTime);
                }
                readonly property int    humidity: parseInt(modelData.humidity) || 0
                readonly property bool   isCurrentHour: WeatherService.isCurrentForecastHour(modelData)
                readonly property int    temperature: parseInt(modelData.temperature) || 0

                implicitHeight: hourlyListView.cardHeight
                implicitWidth: 70
                radius: Appearance.rounding.normal

                ColumnLayout {
                    anchors.fill: parent
                    spacing: Appearance.spacing.small

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: 34

                        Loader {
                            active: forecastCard.isCurrentHour
                            anchors.fill: parent
                            anchors.rightMargin: 3
                            sourceComponent: MaterialShape {
                                color: ColorsService.m3Colors.m3Primary
                                shape: MaterialShape.Cookie4Sided
                            }
                        }

                        StyledText {
                            anchors.centerIn: parent
                            color: forecastCard.isCurrentHour ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.Bold
                            text: `${forecastCard.temperature}°`
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.Bold
                        text: `${forecastCard.humidity}%`
                    }

                    Icon {
                        Layout.alignment: Qt.AlignHCenter
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: Math.round(Appearance.fonts.size.large * 1.35)
                        icon: forecastCard.modelData.weatherIcon
                        type: Icon.Weather
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.Bold
                        text: forecastCard.clockTime
                    }
                }
            }
            model: ScriptModel {
                values: WeatherService.hourlyFromNow(WeatherService.hourlyForecast)
            }
        }
    }
}
