pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Core.Configs
import qs.Components.Base
import qs.Components.Button
import qs.Services.Theme
import qs.Services.Weather
import qs.Modules.Drawers.Weather
import qs.Modules.Drawers.Weather.Pages.Markdown

WeatherDetailPageBase {
    id: root

    content: PageContent {}
    component PageContent: ScrollView {
        id: scroll

        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        anchors.fill: parent
        anchors.topMargin: 20
        contentWidth: availableWidth

        Column {
            id: pageContent

            readonly property var currentScale: scales[selectedTab]
            readonly property var scales: [
                {
                    description: DetailText.usAQI,
                    value: WeatherService.usAQI,
                    category: WeatherService.usAQICategory,
                    bounds: AqiScale.usaBounds,
                    max: 500
                },
                {
                    description: DetailText.euroAQI,
                    value: WeatherService.europeanAQI,
                    category: WeatherService.europeanAQICategory,
                    bounds: AqiScale.europeBounds,
                    max: 250
                }
            ]

            property string       description: currentScale.description
            property int          selectedTab: 0

            spacing: Appearance.spacing.normal
            width: scroll.availableWidth

            WeatherDetailHeader {
                icon: "waves"
                title: qsTr("Air quality")
                onClicked: root.isOpen = false
            }

            WrapperRectangle {
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: content.implicitHeight + 20
                implicitWidth: parent.width
                margin: 10
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: content

                    spacing: Appearance.spacing.normal

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnBackground
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(Appearance.fonts.size.large * 1.5)
                        text: qsTr("Current conditions")
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignLeft
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            text: pageContent.currentScale.value
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            text: pageContent.currentScale.category
                        }
                    }

                    AqiGradientBar {
                        Layout.bottomMargin: 8
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        bounds: pageContent.currentScale.bounds
                        maxValue: pageContent.currentScale.max
                        value: pageContent.currentScale.value
                    }

                    Repeater {
                        model: 2
                        delegate: RowLayout {
                            id: aqiDelegate

                            required property int  index

                            readonly property bool isUSA: aqiDelegate.index === 0

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.large
                                text: aqiDelegate.isUSA ? qsTr("United States AQI:") : qsTr("European AQI:")
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledRect {
                                color: ColorsService.m3Colors.m3Primary
                                implicitHeight: aqiTextValue.implicitHeight + 5
                                implicitWidth: aqiTextValue.implicitWidth + 20
                                radius: Appearance.rounding.full

                                StyledText {
                                    id: aqiTextValue

                                    anchors.centerIn: parent
                                    color: ColorsService.m3Colors.m3OnPrimary
                                    font.pixelSize: Appearance.fonts.size.large
                                    text: aqiDelegate.isUSA ? WeatherService.usAQI : WeatherService.europeanAQI
                                }
                            }
                        }
                    }
                }
            }

            Item {
                implicitHeight: tabGroup.implicitHeight
                implicitWidth: parent.width

                ConnectedButtonGroup {
                    id: tabGroup

                    currentIndex: pageContent.selectedTab
                    fillWidth: true
                    model: [qsTr("United States AQI"), qsTr("European AQI")]
                    width: parent.width
                    onClicked: index => pageContent.selectedTab = index
                }
            }

            StyledRect {
                color: ColorsService.m3Colors.m3Surface
                implicitHeight: aqiDescription.contentHeight + 20
                implicitWidth: parent.width

                border {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    width: 1
                }

                StyledText {
                    id: aqiDescription

                    anchors {
                        fill: parent
                        margins: 10
                    }

                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: pageContent.description
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
