pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Components.Drawer
import qs.Modules.Drawers.Weather.Cards
import qs.Modules.Drawers.Weather.Pages
import qs.Services.Theme
import qs.Services.Weather

Drawer {
    id: root

    readonly property bool anyPageOpen: drawerLoader.item ? drawerLoader.item.anyPageOpen : false // qmllint disable
    readonly property bool onFocusedMonitor: FocusedMonitorState.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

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

            readonly property bool anyPageOpen: activePageKey !== "" && pageIsOpen

            property string        activePageKey: ""
            property bool          pageIsOpen: false
            property real          pageZoomOriginX: 0
            property real          pageZoomOriginY: 0

            function               closeAllPages() {
                pageIsOpen = false;
                if (activeDetailPageLoader.item)
                    activeDetailPageLoader.item.isOpen = false; // qmllint disable missing-property
            }

            function               openPage(pageKey, originX, originY) {
                pageZoomOriginX = originX;
                pageZoomOriginY = originY;
                activePageKey   = pageKey;
                pageIsOpen      = true;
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
                        color: ColorsService.m3Colors.m3OutlineVariant
                        implicitWidth: 6
                        opacity: 0.3
                        radius: Appearance.rounding.small
                    }
                    contentItem: StyledRect {
                        color: ColorsService.m3Colors.m3Primary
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

                    WeatherHeader {}

                    Loader {
                        id: summaryLoader

                        Layout.fillWidth: true
                        active: Configs.weather.enableQuickSummary && GlobalStates.isWeatherPanelOpen
                        asynchronous: true
                        sourceComponent: WrapperRectangle {
                            color: ColorsService.m3Colors.m3SurfaceContainer
                            implicitHeight: summaryText.implicitHeight + 20
                            margin: Appearance.margin.normal
                            radius: Appearance.rounding.normal

                            StyledText {
                                id: summaryText

                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.small
                                horizontalAlignment: Text.AlignLeft
                                text: WeatherService.quickSummaryText
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Loader {
                        Layout.fillWidth: true
                        active: ((WeatherService.hourlyForecast && WeatherService.hourlyForecast.length > 0) || (WeatherService.dailyForecast && WeatherService.dailyForecast.length > 0)) && GlobalStates.isWeatherPanelOpen
                        asynchronous: true
                        sourceComponent: ColumnLayout {
                            spacing: Appearance.spacing.large

                            ForecastHourlyCard {
                                Layout.fillWidth: true
                            }

                            ForecastDailyCard {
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
                            pageKey: "humidity"
                            content: HumidityCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "sun"
                            content: SunCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "pressure"
                            content: PressureCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "visibility"
                            content: VisibilityCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "wind"
                            content: WindCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "uvIndex"
                            content: UvIndexCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "aqi"
                            content: AqiCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "precipitation"
                            content: PrecipitationCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardSize: metricsGrid.cardSize
                            pageKey: "moon"
                            content: MoonCard {
                                anchors.fill: parent
                            }
                        }

                        CloudinessCard {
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

            Loader {
                id: activeDetailPageLoader

                active: drawerContent.activePageKey !== ""
                anchors.fill: parent
                sourceComponent: {
                    switch (drawerContent.activePageKey) {
                    case "humidity":
                        return humidityPageComponent;
                    case "sun":
                        return sunPageComponent;
                    case "pressure":
                        return pressurePageComponent;
                    case "visibility":
                        return visibilityPageComponent;
                    case "wind":
                        return windPageComponent;
                    case "aqi":
                        return aqiPageComponent;
                    case "precipitation":
                        return precipitationPageComponent;
                    case "moon":
                        return moonPageComponent;
                    case "uvIndex":
                        return uvIndexPageComponent;
                    default:
                        return null;
                    }
                }
                onLoaded: {
                    if (!item)
                        return;
                    item.zoomOriginX = drawerContent.pageZoomOriginX; // qmllint disable missing-property
                    item.zoomOriginY = drawerContent.pageZoomOriginY; // qmllint disable missing-property
                    // Defer setting isOpen by one frame so zoom-in transitions smoothly from the clicked card origin.
                    Qt.callLater(() => {
                        if (activeDetailPageLoader.item && drawerContent.pageIsOpen)
                            activeDetailPageLoader.item.isOpen = true; // qmllint disable missing-property
                    });
                }
            }

            Connections {

                function onIsOpenChanged() {
                    if (activeDetailPageLoader.item && !activeDetailPageLoader.item.isOpen) // qmllint disable missing-property
                        drawerContent.pageIsOpen = false;
                }

                function onVisibleChanged() {
                    if (activeDetailPageLoader.item && !activeDetailPageLoader.item.visible && !drawerContent.pageIsOpen) // qmllint disable missing-property
                        drawerContent.activePageKey = "";
                }

                target: activeDetailPageLoader.item
            }

            Component {
                id: humidityPageComponent

                HumidityPage {}
            }

            Component {
                id: sunPageComponent

                SunPage {}
            }

            Component {
                id: pressurePageComponent

                PressurePage {}
            }

            Component {
                id: visibilityPageComponent

                VisibilityPage {}
            }

            Component {
                id: windPageComponent

                WindPage {}
            }

            Component {
                id: aqiPageComponent

                AqiPage {}
            }

            Component {
                id: precipitationPageComponent

                PrecipitationPage {}
            }

            Component {
                id: moonPageComponent

                MoonPage {}
            }

            Component {
                id: uvIndexPageComponent

                UvIndexPage {}
            }
        }
    }

    component Card: Item {
        id: cardRoot

        required property string pageKey

        property int             cardSize: 150
        default property alias   content: cardContent.data

        Layout.alignment: Qt.AlignCenter
        implicitHeight: cardSize
        implicitWidth: cardSize

        Item {
            id: cardContent

            anchors.fill: parent
        }

        RippleMouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            enabled: !root.anyPageOpen
            onClicked: {
                const origin = cardRoot.mapToItem(root, 0, 0);
                if (drawerLoader.item)
                    drawerLoader.item.openPage(cardRoot.pageKey, origin.x + cardRoot.width / 2, origin.y + cardRoot.height / 2); // qmllint disable missing-property
            }
        }
    }
}
