pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Modules.Drawers.Weather.Cards
import qs.Modules.Drawers.Weather.Pages
import qs.Services.Theme
import qs.Services.Weather

Item {
    id: root

    required property bool opened

    readonly property bool anyPageOpen: drawerLoader.item ? drawerLoader.item.anyPageOpen : false // qmllint disable

    clip: true
    onOpenedChanged: {
        if (!opened && drawerLoader.item)
            drawerLoader.item.closeAllPages(); // qmllint disable
    }

    Loader {
        id: drawerLoader

        active: root.opened || root.visible
        anchors.fill: parent
        asynchronous: true
        enabled: root.opened
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
        sourceComponent: Item {
            id: drawerContent

            readonly property bool anyPageOpen: activePageKey !== "" && pageIsOpen
            readonly property Item liftedCard: pageVisible ? activeOriginCard : null
            readonly property real liftedProgress: activeDetailPageLoader.item ? activeDetailPageLoader.item.clampedProgress : 0 // qmllint disable missing-property

            property Item          activeOriginCard: null
            property string        activePageKey: ""
            property bool          pageIsOpen: false
            property bool          pageVisible: false
            property real          pageZoomOriginHeight: 150
            property real          pageZoomOriginRadius: 45
            property int           pageZoomOriginShape: MaterialShape.Square
            property real          pageZoomOriginWidth: 150
            property real          pageZoomOriginX: 0
            property real          pageZoomOriginY: 0

            function               closeAllPages(): void {
                if (activeOriginCard && activeDetailPageLoader.item) {
                    syncOriginFromCard(activeOriginCard, pageZoomOriginRadius, pageZoomOriginShape);
                    activeDetailPageLoader.item.zoomOriginX = pageZoomOriginX; // qmllint disable missing-property
                    activeDetailPageLoader.item.zoomOriginY = pageZoomOriginY; // qmllint disable missing-property
                    activeDetailPageLoader.item.zoomOriginWidth = pageZoomOriginWidth; // qmllint disable missing-property
                    activeDetailPageLoader.item.zoomOriginHeight = pageZoomOriginHeight; // qmllint disable missing-property
                    activeDetailPageLoader.item.zoomOriginRadius = pageZoomOriginRadius; // qmllint disable missing-property
                    activeDetailPageLoader.item.zoomOriginShape = pageZoomOriginShape; // qmllint disable missing-property
                }
                pageIsOpen = false;
                if (activeDetailPageLoader.item)
                    activeDetailPageLoader.item.isOpen = false; // qmllint disable missing-property
            }

            function               openPage(pageKey: string, originCard: Item, originRadius: real, originShape: int): void {
                activeOriginCard = originCard;
                syncOriginFromCard(originCard, originRadius, originShape);
                const reuseExisting = activePageKey === pageKey && activeDetailPageLoader.item !== null;
                activePageKey       = pageKey;
                pageIsOpen          = true;
                if (reuseExisting) {
                    const page            = activeDetailPageLoader.item;
                    page.zoomOriginX      = pageZoomOriginX; // qmllint disable missing-property
                    page.zoomOriginY      = pageZoomOriginY; // qmllint disable missing-property
                    page.zoomOriginWidth  = pageZoomOriginWidth; // qmllint disable missing-property
                    page.zoomOriginHeight = pageZoomOriginHeight; // qmllint disable missing-property
                    page.zoomOriginRadius = pageZoomOriginRadius; // qmllint disable missing-property
                    page.zoomOriginShape  = pageZoomOriginShape; // qmllint disable missing-property
                    page.readyToAnimate   = true; // qmllint disable missing-property
                    page.isOpen           = true; // qmllint disable missing-property
                }
            }

            function               syncOriginFromCard(originCard: Item, originRadius: real, originShape: int): void {
                if (!originCard)
                    return;
                const mapped = originCard.mapToItem(drawerContent, 0, 0);
                if (!isFinite(mapped.x) || !isFinite(mapped.y))
                    return;
                pageZoomOriginX      = mapped.x;
                pageZoomOriginY      = mapped.y;
                pageZoomOriginWidth  = originCard.width;
                pageZoomOriginHeight = originCard.height;
                pageZoomOriginRadius = originRadius;
                pageZoomOriginShape  = originShape;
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
                    visible: root.opened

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
                        active: Configs.weather.enableQuickSummary && root.opened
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
                        active: ((WeatherService.hourlyForecast && WeatherService.hourlyForecast.length > 0) || (WeatherService.dailyForecast && WeatherService.dailyForecast.length > 0)) && root.opened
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
                            cardShape: MaterialShape.Square
                            cardSize: metricsGrid.cardSize
                            pageKey: "humidity"
                            content: HumidityCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Square
                            cardSize: metricsGrid.cardSize
                            pageKey: "sun"
                            content: SunCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Circle
                            cardSize: metricsGrid.cardSize
                            pageKey: "pressure"
                            content: PressureCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Circle
                            cardSize: metricsGrid.cardSize
                            pageKey: "visibility"
                            content: VisibilityCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Circle
                            cardSize: metricsGrid.cardSize
                            pageKey: "wind"
                            content: WindCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Cookie12Sided
                            cardSize: metricsGrid.cardSize
                            pageKey: "uvIndex"
                            content: UvIndexCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Square
                            cardSize: metricsGrid.cardSize
                            pageKey: "aqi"
                            content: AqiCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Square
                            cardSize: metricsGrid.cardSize
                            pageKey: "precipitation"
                            content: PrecipitationCard {
                                anchors.fill: parent
                            }
                        }

                        Card {
                            cardShape: MaterialShape.Square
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
                    item.readyToAnimate   = false; // qmllint disable missing-property
                    item.zoomOriginX      = drawerContent.pageZoomOriginX; // qmllint disable missing-property
                    item.zoomOriginY      = drawerContent.pageZoomOriginY; // qmllint disable missing-property
                    item.zoomOriginWidth  = drawerContent.pageZoomOriginWidth; // qmllint disable missing-property
                    item.zoomOriginHeight = drawerContent.pageZoomOriginHeight; // qmllint disable missing-property
                    item.zoomOriginRadius = drawerContent.pageZoomOriginRadius; // qmllint disable missing-property
                    item.zoomOriginShape  = drawerContent.pageZoomOriginShape; // qmllint disable missing-property
                    // Defer arming animations by one frame so the container snaps to the
                    // clicked widget's exact bounds first, then blooms smoothly from it.
                    Qt.callLater(() => {
                        if (activeDetailPageLoader.item && drawerContent.pageIsOpen) {
                            activeDetailPageLoader.item.readyToAnimate = true; // qmllint disable missing-property
                            activeDetailPageLoader.item.isOpen = true; // qmllint disable missing-property
                        }
                    });
                }
            }

            Connections {

                function onIsOpenChanged() {
                    if (activeDetailPageLoader.item && !activeDetailPageLoader.item.isOpen) { // qmllint disable missing-property
                        if (drawerContent.activeOriginCard) {
                            drawerContent.syncOriginFromCard(drawerContent.activeOriginCard, drawerContent.pageZoomOriginRadius, drawerContent.pageZoomOriginShape);
                            activeDetailPageLoader.item.zoomOriginX = drawerContent.pageZoomOriginX; // qmllint disable missing-property
                            activeDetailPageLoader.item.zoomOriginY = drawerContent.pageZoomOriginY; // qmllint disable missing-property
                            activeDetailPageLoader.item.zoomOriginWidth = drawerContent.pageZoomOriginWidth; // qmllint disable missing-property
                            activeDetailPageLoader.item.zoomOriginHeight = drawerContent.pageZoomOriginHeight; // qmllint disable missing-property
                            activeDetailPageLoader.item.zoomOriginRadius = drawerContent.pageZoomOriginRadius; // qmllint disable missing-property
                            activeDetailPageLoader.item.zoomOriginShape = drawerContent.pageZoomOriginShape; // qmllint disable missing-property
                        }
                        drawerContent.pageIsOpen = false;
                    }
                }

                function onVisibleChanged() {
                    const isNowVisible        = activeDetailPageLoader.item ? activeDetailPageLoader.item.visible : false; // qmllint disable missing-property
                    drawerContent.pageVisible = isNowVisible;
                    if (!isNowVisible && !drawerContent.pageIsOpen) {
                        drawerContent.activePageKey    = "";
                        drawerContent.activeOriginCard = null;
                    }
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

        readonly property bool   isLifted: drawerLoader.item ? drawerLoader.item.liftedCard === cardRoot : false // qmllint disable missing-property
        readonly property real   liftedProgress: drawerLoader.item ? drawerLoader.item.liftedProgress : 0 // qmllint disable missing-property
        readonly property real   visualCornerRadius: {
            if (cardShape === MaterialShape.Circle || cardShape === MaterialShape.Cookie12Sided)
                return width * 0.5;
            return Math.round(width * 0.30);
        }

        property int             cardShape: MaterialShape.Square
        property int             cardSize: 150
        default property alias   content: cardContent.data

        Layout.alignment: Qt.AlignCenter
        implicitHeight: cardSize
        implicitWidth: cardSize

        Item {
            id: cardVisual

            anchors.fill: parent
            opacity: cardRoot.isLifted ? Math.max(0.0, 1.0 - Math.max(0.0, cardRoot.liftedProgress - 0.04) / 0.14) : 1.0
            scale: cardRoot.isLifted ? (1.0 + 0.03 * Math.min(1.0, cardRoot.liftedProgress / 0.18)) : (cardArea.isPressed ? 0.96 : 1.0)
            Behavior on scale {
                enabled: !cardRoot.isLifted

                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }

            Item {
                id: cardContent

                anchors.fill: parent
            }

            RippleMouseArea {
                id: cardArea

                anchors.fill: parent
                containmentMask: shapeHitMask
                cursorShape: Qt.PointingHandCursor
                enabled: !root.anyPageOpen
                layerColor: ColorsService.m3Colors.m3OnSurface
                layerRadius: cardRoot.visualCornerRadius
                rippleColor: ColorsService.m3Colors.m3OnSurface
                onClicked: {
                    if (drawerLoader.item)
                        drawerLoader.item.openPage(cardRoot.pageKey, cardRoot, cardRoot.visualCornerRadius, cardRoot.cardShape); // qmllint disable missing-property
                }

                QtObject {
                    id: shapeHitMask

                    function contains(point: point): bool {
                        const halfWidth  = cardArea.width * 0.5;
                        const halfHeight = cardArea.height * 0.5;
                        if (halfWidth <= 0 || halfHeight <= 0)
                            return false;

                        const dx     = point.x - halfWidth;
                        const dy     = point.y - halfHeight;
                        const radius = Math.min(halfWidth, halfHeight);

                        if (cardRoot.cardShape === MaterialShape.Circle)
                            return (dx * dx + dy * dy) <= (radius * radius);

                        if (cardRoot.cardShape === MaterialShape.Cookie12Sided) {
                            const distance = Math.hypot(dx, dy);
                            const boundary = radius * (0.94 + 0.06 * Math.cos(12 * Math.atan2(dy, dx)));
                            return distance <= boundary;
                        }

                        // MaterialShape.Square (~30% rounded square SDF)
                        const corner         = Math.min(radius, Math.round(cardArea.width * 0.30));
                        const qx             = Math.abs(dx) - (halfWidth - corner);
                        const qy             = Math.abs(dy) - (halfHeight - corner);
                        const signedDistance = Math.min(Math.max(qx, qy), 0) + Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) - corner;
                        return signedDistance <= 0;
                    }
                }
            }
        }
    }
}
