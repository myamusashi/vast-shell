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
                icon: "wb_sunny"
                title: qsTr("UV Index")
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
                        text: qsTr("Today's average")
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignLeft
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            text: WeatherService.uvIndex
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.normal
                            text: WeatherService.uvCategoryLabel(WeatherService.uvIndex)
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 200
                        boundsBehavior: Flickable.StopAtBounds
                        contentHeight: sliderRow.height
                        contentWidth: sliderRow.width
                        flickableDirection: Flickable.HorizontalFlick
                        implicitHeight: 200

                        Row {
                            id: sliderRow

                            spacing: Appearance.spacing.large

                            Repeater {
                                delegate: ColumnLayout {
                                    required property var modelData

                                    spacing: Appearance.spacing.normal

                                    HourlyValueSlider {
                                        from: 0
                                        implicitWidth: 30
                                        to: 10
                                        value: parent.modelData.uvIndex
                                    }

                                    StyledText {
                                        color: ColorsService.m3Colors.m3OnBackground
                                        font.pixelSize: Appearance.fonts.size.normal
                                        text: parent.modelData.compactTime || FormatTimeUtils.convertTo12HourCompact(parent.modelData.time)
                                    }
                                }
                                model: ScriptModel {
                                    objectProp: "fullTime"
                                    values: WeatherService.upcomingHourlyForecast
                                }
                            }
                        }
                    }
                }
            }

            StyledRect {
                color: ColorsService.m3Colors.m3Surface
                implicitHeight: uvIndexDescription.contentHeight + 20
                implicitWidth: parent.width

                border {
                    color: ColorsService.m3Colors.m3OutlineVariant
                    width: 1
                }

                StyledText {
                    id: uvIndexDescription

                    anchors {
                        fill: parent
                        margins: 10
                    }

                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: DetailText.uvIndex
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
