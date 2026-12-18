pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Services.Theme
import qs.Services.Weather
import qs.Modules.Drawers.Weather.Pages.Markdown

WeatherDetailPageBase {
    id: root

    content: PageContent {}
    component PageContent: ScrollView {
        id: scroll

        anchors {
            fill: parent
            topMargin: Appearance.margin.large
        }

        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        contentWidth: availableWidth

        ColumnLayout {
            id: pageContent

            spacing: Appearance.spacing.normal
            width: scroll.availableWidth

            WeatherDetailHeader {
                icon: "rainy"
                title: qsTr("Precipitation")
                onClicked: root.isOpen = false
            }

            WrapperRectangle {
                clip: true
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: content.implicitHeight + Appearance.spacing.large
                implicitWidth: parent.width
                margin: Appearance.margin.normal
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: content

                    spacing: Appearance.spacing.normal

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnBackground
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(Appearance.fonts.size.large * 1.5)
                        text: qsTr("Today's amount")
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignLeft
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            text: WeatherService.precipitation
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            text: "mm"
                        }
                    }

                    Flickable {
                        id: sliderFlick

                        Layout.alignment: Qt.AlignBottom
                        Layout.fillWidth: true
                        Layout.preferredHeight: sliderRow.implicitHeight
                        Layout.topMargin: 24
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        contentHeight: sliderRow.height
                        contentWidth: sliderRow.width
                        flickableDirection: Flickable.HorizontalFlick

                        RowLayout {
                            id: sliderRow

                            spacing: Appearance.spacing.large
                            x: Math.max(0, Math.round((sliderFlick.width - width) / 2))

                            Repeater {
                                model: ScriptModel {
                                    objectProp: "fullTime"
                                    values: WeatherService.upcomingHourlyForecast
                                }
                                delegate: ColumnLayout {
                                    id: precipitationDelegate

                                    required property var modelData

                                    spacing: Appearance.spacing.normal

                                    HourlyValueSlider {
                                        from: 0
                                        handleText: Math.round(value) + "%"
                                        implicitWidth: 30
                                        to: 100
                                        value: precipitationDelegate.modelData.probability
                                    }

                                    StyledText {
                                        color: ColorsService.m3Colors.m3OnBackground
                                        font.pixelSize: Appearance.fonts.size.normal
                                        text: precipitationDelegate.modelData.compactTime || FormatTimeUtils.convertTo12HourCompact(precipitationDelegate.modelData.time)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            StyledRect {
                color: ColorsService.m3Colors.m3Surface
                implicitHeight: precipitationDescription.contentHeight + 20
                implicitWidth: parent.width

                border {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    width: 1
                }

                StyledText {
                    id: precipitationDescription

                    anchors {
                        fill: parent
                        margins: 10
                    }

                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: DetailText.precipitation
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
