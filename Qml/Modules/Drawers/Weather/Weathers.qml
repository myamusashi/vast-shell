pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base.DrawerComponents
import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

import "WeatherItem/Pages" as WeatherPages
import "WeatherItem" as WeatherItems

Drawer {
    id: root

    readonly property bool anyPageOpen: drawerLoader.item ? drawerLoader.item.anyPageOpen : false // qmllint disable
    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: 0
    depth: Math.round(Math.max(Math.min(380, parentHoleWidth), Math.min(520, parentHoleWidth * 0.28)))
    edge: Qt.RightEdge
    filletRadius: 0
    length: root.parentHoleHeight
    open: onFocusedMonitor && GlobalStates.isWeatherPanelOpen
    onOpenChanged: {
        if (!open && drawerLoader.item)
            drawerLoader.item.closeAllPages(); // qmllint disable
    }

    Loader {
        id: drawerLoader

        active: root.onFocusedMonitor && (root.open || root.visible)
        anchors.fill: parent
        asynchronous: true
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
        sourceComponent: Item {
            id: drawerContent

            readonly property bool anyPageOpen: humidityPages.isOpen || sunPages.isOpen || pressurePages.isOpen || visibilityPages.isOpen || windPages.isOpen || uvIndexPages.isOpen || aqiPages.isOpen || precipitationPages.isOpen || moonPages.isOpen

            function               closeAllPages() {
                humidityPages.isOpen      = false;
                sunPages.isOpen           = false;
                pressurePages.isOpen      = false;
                visibilityPages.isOpen    = false;
                windPages.isOpen          = false;
                uvIndexPages.isOpen       = false;
                aqiPages.isOpen           = false;
                precipitationPages.isOpen = false;
                moonPages.isOpen          = false;
            }

            Flickable {
                id: flickable

                anchors.fill: parent
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                contentHeight: contentColumn.implicitHeight + 40
                contentWidth: width
                ScrollBar.vertical: ScrollBar {
                    id: scrollBar

                    policy: ScrollBar.AsNeeded
                    width: 6
                    background: StyledRect {
                        color: Colours.m3Colors.m3OutlineVariant
                        implicitWidth: 6
                        opacity: 0.3
                        radius: Appearance.rounding.small
                    }
                    contentItem: StyledRect {
                        color: Colours.m3Colors.m3Primary
                        implicitWidth: 6
                        opacity: scrollBar.pressed ? 0.8 : 0.5
                        radius: Appearance.rounding.small
                    }

                    anchors {
                        bottom: flickable.bottom
                        right: flickable.right
                        top: flickable.top
                    }
                }

                ColumnLayout {
                    id: contentColumn

                    spacing: Appearance.spacing.normal
                    visible: GlobalStates.isWeatherPanelOpen

                    anchors {
                        left: parent.left
                        margins: 20
                        right: parent.right
                        top: parent.top
                    }

                    Headers {}

                    Loader {
                        id: summaryLoader

                        Layout.fillWidth: true
                        active: Configs.weather.enableQuickSummary && GlobalStates.isWeatherPanelOpen
                        asynchronous: true
                        sourceComponent: WrapperRectangle {
                            color: Colours.m3Colors.m3SurfaceContainer
                            implicitHeight: summaryText.implicitHeight + 20
                            margin: Appearance.margin.normal
                            radius: Appearance.rounding.normal

                            StyledText {
                                id: summaryText

                                color: Colours.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.small
                                horizontalAlignment: Text.AlignLeft
                                text: Weather.quickSummaryText
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Loader {
                        Layout.fillWidth: true
                        active: ((Weather.hourlyForecast && Weather.hourlyForecast.length > 0) || (Weather.dailyForecast && Weather.dailyForecast.length > 0)) && GlobalStates.isWeatherPanelOpen
                        asynchronous: true
                        sourceComponent: ColumnLayout {
                            spacing: Appearance.spacing.large

                            WeatherItems.ForecastHourly {
                                Layout.fillWidth: true
                            }

                            WeatherItems.ForecastDaily {
                                Layout.fillWidth: true
                            }
                        }
                    }

                    GridLayout {
                        id: metricsGrid

                        readonly property int cardSize: Math.max(136, Math.min(180, Math.floor((width - columnSpacing) / 2)))

                        Layout.alignment: Qt.AlignCenter
                        Layout.fillWidth: true
                        columnSpacing: Appearance.spacing.large
                        columns: 2
                        rowSpacing: Appearance.spacing.large

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: humidityPages
                            content: WeatherItems.Humidity {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: sunPages
                            content: WeatherItems.Sun {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: pressurePages
                            content: WeatherItems.Pressure {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: visibilityPages
                            content: WeatherItems.Visibility {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: windPages
                            content: WeatherItems.Wind {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: uvIndexPages
                            content: WeatherItems.UVIndex {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: aqiPages
                            content: WeatherItems.AQI {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: precipitationPages
                            content: WeatherItems.Precipitation {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            zoomPage: moonPages
                            content: WeatherItems.Moon {
                                anchors.fill: parent
                            }
                        }

                        WeatherItems.Cloudiness {
                            Layout.alignment: Qt.AlignCenter
                            implicitHeight: metricsGrid.cardSize
                            implicitWidth: metricsGrid.cardSize
                        }
                    }

                    Item {
                        Layout.fillHeight: true
                        Layout.preferredHeight: 20
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: drawerContent.anyPageOpen
                hoverEnabled: true
                visible: drawerContent.anyPageOpen
                onClicked: {}
                onPressed: {}
                onReleased: {}
            }

            WeatherPages.Humidity {
                id: humidityPages
            }

            WeatherPages.Sun {
                id: sunPages
            }

            WeatherPages.Pressure {
                id: pressurePages
            }

            WeatherPages.Visibility {
                id: visibilityPages
            }

            WeatherPages.Wind {
                id: windPages
            }

            WeatherPages.AQI {
                id: aqiPages
            }

            WeatherPages.Precipitation {
                id: precipitationPages
            }

            WeatherPages.Moon {
                id: moonPages
            }

            WeatherPages.UVIndex {
                id: uvIndexPages
            }
        }
    }

    component Card: Item {
        id: cardRoot

        required property var  zoomPage

        property int           cardSize: 150
        default property alias content: cardContent.data

        Layout.alignment: Qt.AlignCenter
        implicitHeight: cardSize
        implicitWidth: cardSize

        Item {
            id: cardContent

            anchors.fill: parent
        }

        MArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            enabled: !root.anyPageOpen
            onClicked: {
                cardRoot.zoomPage.zoomOriginX = cardRoot.mapToItem(root, 0, 0).x + cardRoot.width / 2;
                cardRoot.zoomPage.zoomOriginY = cardRoot.mapToItem(root, 0, 0).y + cardRoot.height / 2;
                cardRoot.zoomPage.isOpen      = true;
            }
        }
    }
}
