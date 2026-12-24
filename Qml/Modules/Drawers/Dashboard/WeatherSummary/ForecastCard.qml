pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Weather

StyledRect {
    id: root

    required property var    modelData

    readonly property string clockTime: {
        if (root.daily)
            return "";
        const rawTime = root.modelData.time || "";
        return root.modelData.compactTime || FormatTimeUtils.convertTo12HourCompact(rawTime.split(" ")[1] || rawTime);
    }
    readonly property string dateLabel: root.modelData.dateFormatted || root.modelData.date || ""
    readonly property string dayLabel: {
        if (!root.daily)
            return "";
        const isoDate = root.modelData.date || "";
        if (!isoDate)
            return "";
        if (isoDate === root.todayIsoDate)
            return qsTr("Today");
        const parts = isoDate.split("-");
        if (parts.length !== 3)
            return root.modelData.day || "";
        const parsedDate = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
        return Qt.locale().dayName(parsedDate.getDay(), Locale.ShortFormat);
    }
    readonly property int    humidity: parseInt(root.modelData.humidity) || 0
    readonly property bool   isHighlighted: root.daily ? (root.modelData.date || "") === root.todayIsoDate : WeatherService.isCurrentForecastHour(root.modelData)
    readonly property int    maxTemperature: parseInt(root.modelData.maxTemp) || 0
    readonly property int    minTemperature: parseInt(root.modelData.minTemp) || 0
    readonly property string primaryLabel: root.daily ? root.dayLabel : root.clockTime
    readonly property int    rainChance: parseInt(root.daily ? root.modelData.rainProbability : root.modelData.probability) || 0
    readonly property bool   showSecondaryDetail: root.height >= 122
    readonly property int    temperature: parseInt(root.modelData.temperature) || 0
    readonly property string tooltipText: root.daily ? qsTr("%1 (%2) · %3° / %4° · Rain %5% · Humidity %6%").arg(root.dayLabel).arg(root.dateLabel).arg(root.maxTemperature).arg(root.minTemperature).arg(root.rainChance).arg(root.humidity) : qsTr("%1 · %2° · Rain %3% · Humidity %4% · Wind %5 km/h").arg(root.clockTime).arg(root.temperature).arg(root.rainChance).arg(root.humidity).arg(root.windSpeed)
    readonly property int    windSpeed: Math.round(Number(root.modelData.windSpeed) || 0)

    property bool            daily: false
    property string          todayIsoDate: ""

    radius: Appearance.rounding.small

    ColumnLayout {
        id: cardContent

        readonly property real contentMinimumHeight: temperatureSection.implicitHeight + Math.max(weatherIcon.implicitHeight, weatherIcon.font.pixelSize) + Math.max(rainRow.implicitHeight, rainText.font.pixelSize) + (secondaryDetailRow.visible ? Math.max(secondaryDetailRow.implicitHeight, secondaryText.font.pixelSize) : 0) + Math.max(primaryLabelText.implicitHeight, primaryLabelText.font.pixelSize)
        readonly property int  spaceSlots: secondaryDetailRow.visible ? 6 : 5

        anchors.centerIn: parent
        spacing: Math.max(2, Math.min(8, Math.round((root.height - contentMinimumHeight) / spaceSlots)))
        width: Math.max(0, root.width - 8)

        Item {
            id: temperatureSection

            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            implicitHeight: 30

            Item {
                anchors.centerIn: parent
                height: 30
                visible: !root.daily
                width: 30

                Loader {
                    active: !root.daily && root.isHighlighted
                    anchors.fill: parent
                    anchors.rightMargin: 2
                    sourceComponent: MaterialShape {
                        color: ColorsService.m3Colors.m3Primary
                        shape: MaterialShape.Cookie4Sided
                    }
                }

                StyledText {
                    anchors.centerIn: parent
                    color: root.isHighlighted ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.Bold
                    text: `${root.temperature}°`
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0
                visible: root.daily

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    color: root.isHighlighted ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.medium
                    font.weight: Font.Bold
                    text: `${root.maxTemperature}°`
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: `${root.minTemperature}°`
                }
            }
        }

        Icon {
            id: weatherIcon

            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: Math.round(Appearance.fonts.size.large * 1.25)
            icon: root.modelData.weatherIcon || ""
            type: Icon.Weather
        }

        RowLayout {
            id: rainRow

            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: false
            spacing: 2

            Icon {
                color: ColorsService.m3Colors.m3Primary
                font.pixelSize: Appearance.fonts.size.small
                icon: WeatherIcon.raindrop
                type: Icon.Weather
            }

            StyledText {
                id: rainText

                color: ColorsService.m3Colors.m3Primary
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.DemiBold
                text: `${root.rainChance}%`
            }
        }

        RowLayout {
            id: secondaryDetailRow

            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: false
            Layout.maximumWidth: cardContent.width
            spacing: 2
            visible: root.showSecondaryDetail

            Icon {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                icon: WeatherIcon.strongWind
                type: Icon.Weather
                visible: !root.daily
            }

            StyledText {
                id: secondaryText

                Layout.maximumWidth: root.daily ? cardContent.width : Math.max(0, cardContent.width - 14)
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                horizontalAlignment: Text.AlignHCenter
                text: root.daily ? root.dateLabel : `${root.windSpeed} km/h`
            }
        }

        StyledText {
            id: primaryLabelText

            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: cardContent.width
            color: root.isHighlighted ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            text: root.primaryLabel
        }
    }

    Tooltip {
        anchorItem: root
        text: root.tooltipText
    }
}
