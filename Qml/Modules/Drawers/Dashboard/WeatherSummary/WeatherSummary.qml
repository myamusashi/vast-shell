pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Weather

ColumnLayout {
    id: root

    readonly property string todayIsoDate: Qt.formatDate(CelestialProgress.now, "yyyy-MM-dd")

    property bool            showDaily: false

    Layout.fillHeight: true
    Layout.fillWidth: true
    onShowDailyChanged: forecastListView.positionViewAtBeginning()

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
        id: forecastContainer

        Layout.fillHeight: true
        Layout.fillWidth: true
        clip: true
        color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.1)
        radius: Appearance.rounding.normal

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Appearance.margin.normal
            spacing: Appearance.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                Icon {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: root.showDaily ? IconMap.calendarMonth : IconMap.schedule
                    type: Icon.Material
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: qsTr("Forecast")
                }

                ConnectedButtonGroup {
                    id: forecastModeToggle

                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 24
                    compact: true
                    currentIndex: root.showDaily ? 1 : 0
                    model: [qsTr("Hourly"), qsTr("Daily")]
                    textSize: Appearance.fonts.size.small
                    onClicked: index => root.showDaily = index === 1
                }
            }

            Item {
                id: forecastListArea

                Layout.fillHeight: true
                Layout.fillWidth: true

                ListView {
                    id: forecastListView

                    readonly property real cardWidth: 74
                    readonly property real totalContentWidth: count > 0 ? (count * cardWidth + Math.max(0, count - 1) * spacing) : 0

                    anchors.centerIn: parent
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 160
                    clip: true
                    height: forecastListArea.height
                    interactive: totalContentWidth > forecastListArea.width
                    orientation: ListView.Horizontal
                    spacing: 6
                    width: totalContentWidth > 0 ? Math.min(forecastListArea.width, totalContentWidth) : forecastListArea.width
                    onInteractiveChanged: {
                        if (!interactive)
                            returnToBounds();
                    }
                    delegate: ForecastCard {
                        daily: root.showDaily
                        implicitHeight: forecastListView.height
                        implicitWidth: forecastListView.cardWidth
                        todayIsoDate: root.todayIsoDate
                    }
                    model: ScriptModel {
                        values: root.showDaily ? WeatherService.dailyForecast : WeatherService.hourlyFromNow(WeatherService.hourlyForecast)
                    }
                }
            }
        }
    }
}
