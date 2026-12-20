pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Components.Button
import qs.Components.Feedback
import qs.Components.Tooltip
import qs.Services.Theme
import qs.Services.Weather

ColumnLayout {
    id: root

    Layout.fillHeight: true
    Layout.fillWidth: true
    spacing: Appearance.spacing.normal

    Progress {
        Layout.alignment: Qt.AlignTop
        Layout.fillWidth: true
        Layout.preferredHeight: condition ? 4 : 0
        condition: WeatherService.isInitialLoading || WeatherService.isRefreshing
    }

    StyledRect {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        color: ColorsService.m3Colors.m3SurfaceContainer
        radius: Appearance.rounding.full

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Appearance.margin.normal
            anchors.rightMargin: Appearance.margin.normal
            spacing: Appearance.spacing.small

            Icon {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.locationOn
                type: Icon.Material
            }

            StyledText {
                id: locationText

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                text: WeatherService.locationName + ", " + WeatherService.locationRegion + ", " + WeatherService.locationCountry

                Tooltip {
                    anchorItem: locationText
                    enabled: locationText.truncated
                    text: locationText.text
                }
            }

            FloatingButton {
                Layout.alignment: Qt.AlignRight
                backgroundRadius: Appearance.rounding.normal
                buttonEnabled: WeatherService.canRefresh
                color: "transparent"
                disabledTooltipText: qsTr("Refreshing weather…")
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.name: "refresh"
                icon.size: Appearance.fonts.size.large * 1.5
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Refresh weather")
                onClicked: WeatherService.refresh()
            }
        }
    }

    RowLayout {
        Layout.fillHeight: true
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        ColumnLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            spacing: Appearance.spacing.normal

            RowLayout {
                Layout.alignment: Qt.AlignTop | Qt.AlignLeft
                spacing: Appearance.spacing.small

                StyledText {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 1.5)
                    font.weight: Font.DemiBold
                    text: WeatherService.temperature + "°"
                }

                Icon {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 1.5)
                    icon: WeatherService.weatherIcon
                    type: Icon.Weather
                }
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                Layout.alignment: Qt.AlignBottom | Qt.AlignLeft
                spacing: Appearance.spacing.normal

                RowLayout {
                    spacing: Appearance.spacing.small

                    Icon {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.normal
                        themedIcon: IconMap.arrowUpward
                        type: Icon.Material
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: `${WeatherService.temperatureMax}°`
                    }
                }

                RowLayout {
                    spacing: Appearance.spacing.small

                    Icon {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.normal
                        themedIcon: IconMap.arrowDownward
                        type: Icon.Material
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: `${WeatherService.temperatureMin}°`
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            spacing: Appearance.spacing.small

            StyledText {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.medium
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignRight
                text: WeatherService.weatherCondition
            }

            StyledText {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                horizontalAlignment: Text.AlignRight
                text: qsTr("Feels like %1°").arg(WeatherService.feelsLike)
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                Layout.alignment: Qt.AlignBottom | Qt.AlignRight
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                Item {
                    Layout.fillWidth: true
                }

                Icon {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: IconMap.update
                    type: Icon.Material
                }

                StyledText {
                    Layout.maximumWidth: Math.max(40, parent.width - 28)
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: FormatTimeUtils.formatTimestampRelative(parseInt(WeatherService.lastUpdateWeather))
                }
            }
        }
    }
}
