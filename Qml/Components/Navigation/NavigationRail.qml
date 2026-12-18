pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property real expandedWidth: 220

    property string        actionButtonIcon: ""
    property string        actionButtonLabel: ""
    property color         backgroundColor: ColorsService.m3Colors.m3SurfaceContainerLow
    property int           currentIndex: 0
    property Item          currentItem: null
    property bool          expanded: true
    property bool          initialized: false
    property var           model: []
    property real          scrollPosition: 0

    signal                 actionButtonTriggered
    signal                 activated(int index)

    function               ensureCurrentItemVisible(): void {
        scrollItemIntoView(root.currentItem);
    }

    function               scrollItemIntoView(item: Item): void {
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
            const headerMargin = item.index === 0 ? (Appearance.spacing.large * 2 + Appearance.fonts.size.large) : Appearance.spacing.large;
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

    function               sectionBaseIndex(sectionIndex) {
        let sum = 0;
        for (let i = 0; i < sectionIndex; i++)
            sum += model[i]?.items?.length ?? 0;
        return sum;
    }

    Component.onCompleted: Qt.callLater(() => root.initialized = true)
    onScrollPositionChanged: destinationsFlick.restoreScroll()
    implicitHeight: parent ? parent.height : 480
    implicitWidth: expandedWidth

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
            sourceComponent: WrapperItem {
                id: actionButtonItem

                implicitHeight: 56
                states: [
                    State {
                        name: "compact"
                        when: !root.expanded

                        // qmllint disable Quick.property-changes-parsed

                        PropertyChanges {
                            implicitWidth: 56
                            target: actionButtonItem
                        }
                    },
                    State {
                        name: "expanded"
                        when: root.expanded

                        PropertyChanges {
                            implicitWidth: railColumn.width - Appearance.margin.normal * 2
                            target: actionButtonItem
                        }
                    }
                    // qmllint enable Quick.property-changes-parsed


                ]
                transitions: Transition {

                    ParallelAnimation {

                        NAnim {
                            properties: "implicitWidth"
                        }
                    }
                }

                RippleMouseArea {
                    layerRadius: Appearance.rounding.large
                    layerRect.opacity: 0.0
                    onClicked: root.actionButtonTriggered()

                    StyledRect {
                        anchors.fill: parent
                        color: ColorsService.m3Colors.m3PrimaryContainer
                        radius: Appearance.rounding.large

                        Icon {
                            id: actionButtonLeadingIcon

                            anchors.left: parent.left
                            anchors.leftMargin: Appearance.margin.normal
                            anchors.verticalCenter: parent.verticalCenter
                            color: ColorsService.m3Colors.m3OnPrimaryContainer
                            font.pixelSize: Appearance.fonts.size.larger
                            icon: root.actionButtonIcon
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
                            Behavior on opacity {
                                NAnim {}
                            }
                        }
                    }
                }
            }
        }

        Item {
            height: Appearance.spacing.large + Appearance.spacing.normal - Appearance.spacing.small * 2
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
                target: destinationsFlick
                onWheel: event => {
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

                            height: sectionColumn.topGap + headerLabel.implicitHeight + Appearance.spacing.small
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
                                text: sectionColumn.modelData.label ?? ""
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
                                height: implicitHeight
                                icon: modelData.icon ?? ""
                                label: modelData.label ?? ""
                                selected: sectionColumn.baseIndex + index === root.currentIndex
                                width: destinationsColumn.width - Appearance.margin.normal * 2
                                x: Appearance.margin.normal
                                onSelectedChanged: {
                                    if (selected) {
                                        root.currentItem = railItem;
                                        if (root.initialized)
                                            root.scrollItemIntoView(railItem);
                                    }
                                }
                                onTriggered: {
                                    root.currentIndex = sectionColumn.baseIndex + index;
                                    root.activated(sectionColumn.baseIndex + index);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
