pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property real      compactWidth: 56 + Appearance.margin.normal * 2
    readonly property real      expandedWidth: 220

    property string             actionButtonIcon: ""
    property string             actionButtonLabel: ""
    property color              backgroundColor: ColorsService.m3Colors.m3SurfaceContainerLow
    property int                currentIndex: 0
    property NavigationRailItem currentItem: null
    property bool               expanded: true
    property bool               initialized: false
    property var                model: []
    property real               scrollPosition: 0

    signal                      actionButtonTriggered
    signal                      activated(int index)

    function                    ensureCurrentItemVisible(): void {
        scrollItemIntoView(root.currentItem);
    }

    function                    scrollItemIntoView(item: NavigationRailItem): void {
        if (!item || destinationsFlick.height <= 0 || destinationsFlick.contentHeight <= destinationsFlick.height)
            return;

        const itemPos = item.mapToItem(destinationsColumn, 0, 0);
        if (!isFinite(itemPos.y))
            return;

        const itemTop    = itemPos.y;
        const itemBottom = itemTop + item.height;
        const viewTop    = destinationsFlick.contentY;
        const viewBottom = viewTop + destinationsFlick.height;
        const maxY       = Math.max(0, destinationsFlick.contentHeight - destinationsFlick.height);

        let targetY      = destinationsFlick.contentY;
        if (itemTop < viewTop) {
            const headerMargin = item.firstInSection ? (Appearance.spacing.large * 2 + Appearance.fonts.size.large) : Appearance.spacing.large;
            targetY            = Math.max(0, itemTop - headerMargin);
        } else if (itemBottom > viewBottom) {
            targetY = Math.min(maxY, itemBottom - destinationsFlick.height + Appearance.spacing.large);
        }

        if (Math.abs(targetY - destinationsFlick.contentY) > 0.5) {
            root.scrollPosition = targetY;
            scrollAnimation.stop();
            scrollAnimation.to = targetY;
            scrollAnimation.restart();
        }
    }

    function                    sectionBaseIndex(sectionIndex: int): int {
        let sum = 0;
        for (let i = 0; i < sectionIndex; i++)
            sum += model[i]?.items?.length ?? 0;
        return sum;
    }

    Component.onCompleted: Qt.callLater(() => root.initialized = true)
    onScrollPositionChanged: destinationsFlick.restoreScroll()
    implicitHeight: parent ? parent.height : 480
    implicitWidth: expanded ? expandedWidth : compactWidth
    Behavior on implicitWidth {
        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }

    StyledRect {
        anchors.fill: parent
        color: root.backgroundColor
        radius: 0
    }

    Column {
        id: railColumn

        anchors.bottomMargin: Appearance.margin.normal
        anchors.fill: parent
        anchors.topMargin: Appearance.margin.normal
        spacing: Appearance.spacing.small

        Item {
            height: Appearance.spacing.large - Appearance.spacing.small * 2
            visible: actionButtonLoader.active
            width: 1
        }

        Loader {
            id: actionButtonLoader

            active: root.actionButtonIcon !== ""
            anchors.left: parent.left
            anchors.leftMargin: Appearance.margin.normal
            visible: active
            sourceComponent: Item {
                id: actionButtonItem

                activeFocusOnTab: true
                implicitHeight: 56
                implicitWidth: root.expanded ? railColumn.width - Appearance.margin.normal * 2 : 56
                Behavior on implicitWidth {
                    SpatialAnim {
                        speed: SpatialAnim.Default
                    }
                }
                Keys.onReturnPressed: event => {
                    root.actionButtonTriggered();
                    event.accepted = true;
                }
                Keys.onSpacePressed: event => {
                    root.actionButtonTriggered();
                    event.accepted = true;
                }

                Elevation {
                    anchors.fill: actionButtonBackground
                    level: actionArea.isHovered && !actionArea.isPressed ? 4 : 3
                    radius: actionButtonBackground.radius
                }

                StyledRect {
                    id: actionButtonBackground

                    anchors.fill: parent
                    color: ColorsService.m3Colors.m3PrimaryContainer
                    radius: actionArea.isPressed ? Appearance.rounding.medium : Appearance.rounding.largeToken
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                    Behavior on radius {
                        SpatialAnim {
                            speed: SpatialAnim.Fast
                        }
                    }
                }

                FocusRing {
                    active: actionButtonItem.activeFocus
                    radius: actionButtonBackground.radius
                }

                Icon {
                    id: actionButtonLeadingIcon

                    anchors.verticalCenter: parent.verticalCenter
                    color: ColorsService.m3Colors.m3OnPrimaryContainer
                    font.pixelSize: Appearance.fonts.size.larger
                    icon: root.actionButtonIcon
                    x: root.expanded ? Appearance.margin.normal : Math.round((parent.width - width) / 2)
                    Behavior on x {
                        SpatialAnim {
                            speed: SpatialAnim.Default
                        }
                    }
                }

                StyledText {
                    anchors.left: actionButtonLeadingIcon.right
                    anchors.leftMargin: Appearance.spacing.normal
                    anchors.right: parent.right
                    anchors.rightMargin: Appearance.margin.normal
                    anchors.verticalCenter: parent.verticalCenter
                    color: ColorsService.m3Colors.m3OnPrimaryContainer
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.Medium
                    opacity: root.expanded ? 1 : 0
                    text: root.actionButtonLabel
                    visible: opacity > 0.01
                    Behavior on opacity {
                        EffectsAnim {
                            speed: EffectsAnim.Fast
                        }
                    }
                }

                RippleMouseArea {
                    id: actionArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    isFocused: actionButtonItem.activeFocus
                    layerColor: ColorsService.m3Colors.m3OnPrimaryContainer
                    layerRadius: actionButtonBackground.radius
                    rippleColor: ColorsService.m3Colors.m3OnPrimaryContainer
                    onClicked: root.actionButtonTriggered()
                }
            }
        }

        Item {
            height: Appearance.spacing.large + Appearance.spacing.normal - Appearance.spacing.small * 2
            visible: actionButtonLoader.active
            width: 1
        }

        Flickable {
            id: destinationsFlick

            function restoreScroll(): void {
                if (destinationsFlick.moving || scrollAnimation.running || destinationsFlick.contentHeight <= destinationsFlick.height || destinationsFlick.height <= 0)
                    return;
                const maxY    = Math.max(0, destinationsFlick.contentHeight - destinationsFlick.height);
                const targetY = Math.min(maxY, Math.max(0, root.scrollPosition));
                if (Math.abs(destinationsFlick.contentY - targetY) > 0.5)
                    destinationsFlick.contentY = targetY;
            }

            boundsBehavior: Flickable.StopAtBounds
            boundsMovement: Flickable.StopAtBounds
            clip: true
            contentHeight: destinationsColumn.height
            contentWidth: width
            flickableDirection: Flickable.VerticalFlick
            height: railColumn.height - y
            width: railColumn.width
            onContentHeightChanged: destinationsFlick.restoreScroll()
            onContentYChanged: {
                if (destinationsFlick.moving)
                    root.scrollPosition = destinationsFlick.contentY;
                else
                    destinationsFlick.restoreScroll();
            }
            onHeightChanged: destinationsFlick.restoreScroll()
            onMovingChanged: {
                if (moving)
                    scrollAnimation.stop();
            }

            NumberAnimation {
                id: scrollAnimation

                duration: 250
                easing.type: Easing.OutCubic
                property: "contentY"
                target: destinationsFlick
            }

            WheelHandler {
                onWheel: event => {
                    if (destinationsFlick.contentHeight <= destinationsFlick.height) {
                        event.accepted = false;
                        return;
                    }
                    scrollAnimation.stop();
                    const maxY                 = Math.max(0, destinationsFlick.contentHeight - destinationsFlick.height);
                    const nextY                = Math.max(0, Math.min(maxY, destinationsFlick.contentY - event.angleDelta.y));
                    root.scrollPosition        = nextY;
                    destinationsFlick.contentY = nextY;
                }
            }

            Column {
                id: destinationsColumn

                spacing: railColumn.spacing
                width: destinationsFlick.width

                Repeater {
                    model: root.model
                    delegate: Column {
                        id: sectionColumn

                        required property int index
                        required property var modelData

                        readonly property int baseIndex: root.sectionBaseIndex(index)
                        readonly property int topGap: index === 0 ? Appearance.spacing.small : Appearance.spacing.large

                        spacing: 0
                        width: destinationsColumn.width

                        Item {
                            id: sectionHeader

                            height: root.expanded ? (sectionColumn.topGap + headerLabel.implicitHeight + Appearance.spacing.small) : (sectionColumn.index === 0 ? 0 : Appearance.spacing.small)
                            visible: height > 0
                            width: parent.width

                            StyledText {
                                id: headerLabel

                                anchors.left: parent.left
                                anchors.leftMargin: Appearance.margin.normal
                                anchors.right: parent.right
                                anchors.rightMargin: Appearance.margin.normal
                                anchors.verticalCenter: parent.verticalCenter
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.large
                                font.weight: Font.Medium
                                opacity: root.expanded ? 1 : 0
                                text: sectionColumn.modelData.label ?? ""
                                visible: opacity > 0
                                Behavior on opacity {
                                    EffectsAnim {
                                        speed: EffectsAnim.Fast
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: sectionColumn.modelData.items ?? []
                            delegate: NavigationRailItem {
                                id: railItem

                                required property int index
                                required property var modelData

                                badgeDot: modelData.badgeDot ?? false
                                badgeText: modelData.badgeText ?? ""
                                expanded: root.expanded
                                firstInSection: index === 0
                                height: implicitHeight
                                icon: modelData.icon ?? ""
                                label: modelData.label ?? ""
                                selected: sectionColumn.baseIndex + index === root.currentIndex
                                themedIcon: modelData.themedIcon ?? null
                                width: destinationsColumn.width - Appearance.margin.normal * 2
                                x: Appearance.margin.normal
                                Component.onCompleted: {
                                    if (selected)
                                        root.currentItem = railItem;
                                }
                                onSelectedChanged: {
                                    if (selected) {
                                        root.currentItem = railItem;
                                        if (root.initialized)
                                            root.scrollItemIntoView(railItem);
                                    }
                                }
                                onTriggered: root.activated(sectionColumn.baseIndex + index)
                            }
                        }
                    }
                }
            }
        }
    }
}
