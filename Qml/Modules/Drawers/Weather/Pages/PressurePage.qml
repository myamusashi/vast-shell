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

        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        anchors.fill: parent
        anchors.topMargin: 20
        contentWidth: availableWidth

        Column {
            id: pageContent

            spacing: Appearance.spacing.normal
            width: scroll.availableWidth

            WeatherDetailHeader {
                icon: "compress"
                title: qsTr("Pressure")
                onClicked: root.isOpen = false
            }

            WrapperRectangle {
                clip: true
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: content.implicitHeight + 20
                implicitWidth: parent.width
                margin: 10
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: content

                    spacing: Appearance.spacing.normal

                    StyledText {
                        color: ColorsService.m3Colors.m3OnBackground
                        font.pixelSize: Appearance.fonts.size.large * 1.5
                        text: qsTr("Current conditions")
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignLeft
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            text: WeatherService.pressure
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            text: "hPa"
                        }
                    }

                    Flickable {
                        Layout.alignment: Qt.AlignBottom
                        Layout.fillWidth: true
                        Layout.preferredHeight: sliderRow.implicitHeight
                        Layout.topMargin: Appearance.margin.small
                        boundsBehavior: Flickable.StopAtBounds
                        contentHeight: sliderRow.height
                        contentWidth: sliderRow.width
                        flickableDirection: Flickable.HorizontalFlick

                        RowLayout {
                            id: sliderRow

                            spacing: Appearance.spacing.large

                            Repeater {
                                model: ScriptModel {
                                    objectProp: "fullTime"
                                    values: WeatherService.upcomingHourlyForecast
                                }
                                delegate: ColumnLayout {
                                    id: hourlyDelegate

                                    required property int index
                                    required property var modelData

                                    spacing: Appearance.spacing.normal

                                    HourlyValueSlider {
                                        Layout.alignment: Qt.AlignHCenter
                                        from: 0
                                        handleIcon: hourlyDelegate.modelData.pressureTrendIcon || WeatherService.pressureTrendIcon(hourlyDelegate.modelData.pressure, hourlyDelegate.index)
                                        implicitWidth: 30
                                        to: 1500
                                        value: hourlyDelegate.modelData.pressure
                                    }

                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignHCenter

                                        StyledText {
                                            Layout.alignment: Qt.AlignHCenter
                                            color: ColorsService.m3Colors.m3OnBackground
                                            font.pixelSize: Appearance.fonts.size.normal
                                            text: hourlyDelegate.modelData.pressure
                                        }

                                        StyledText {
                                            Layout.alignment: Qt.AlignHCenter
                                            color: ColorsService.m3Colors.m3OnBackground
                                            font.pixelSize: Appearance.fonts.size.normal
                                            text: hourlyDelegate.modelData.compactTime || FormatTimeUtils.convertTo12HourCompact(hourlyDelegate.modelData.time)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            StyledRect {
                color: ColorsService.m3Colors.m3Surface
                implicitHeight: pressureDescription.contentHeight + 20
                implicitWidth: parent.width

                border {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    width: 1
                }

                StyledText {
                    id: pressureDescription

                    anchors {
                        fill: parent
                        margins: 10
                    }

                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: DetailText.pressure
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
