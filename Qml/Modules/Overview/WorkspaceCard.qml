pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    required property bool   allowHover
    required property bool   allowTileDrag
    required property bool   captureEnabled
    required property string draggedWindowAddress
    required property bool   isDragOver
    required property bool   isHovered
    required property bool   isKeyboardFocused
    required property bool   isLockedSource
    required property bool   isMonitorActive
    required property bool   isNewWorkspaceCard
    required property bool   isSelected
    required property real   monitorHeight
    required property real   monitorWidth
    required property real   monitorX
    required property real   monitorY
    required property string wallpaperSource
    required property string workspaceAddress
    required property string workspaceName
    required property var    workspaceToplevels

    readonly property color  cardBorderColor: {
        if (root.isDragOver)
            return ColorsService.m3Colors.m3Tertiary;
        if (root.isUrgent)
            return root.urgentColor;
        return OverviewService.workspaceCardBorderColor(root.isDragOver, root.isKeyboardFocused, root.isSelected, root.isHovered);
    }
    readonly property int    cardBorderWidth: (root.isKeyboardFocused || root.isDragOver || root.isUrgent) ? 2 : 1
    readonly property int    elevationLevel: (root.isKeyboardFocused || root.isDragOver || root.isUrgent) ? 3 : ((root.isSelected || root.isHovered) ? 2 : 1)
    readonly property color  headerTextColor: {
        if (root.isDragOver)
            return ColorsService.m3Colors.m3Tertiary;
        if (root.isUrgent)
            return root.urgentColor;
        if (root.isMonitorActive || root.isKeyboardFocused)
            return ColorsService.m3Colors.m3Primary;
        return ColorsService.m3Colors.m3OnSurface;
    }
    readonly property bool   isUrgent: !root.isNewWorkspaceCard && (HyprlandService.isWorkspaceAddressUrgent(root.workspaceAddress) || HyprlandService.hasUrgentToplevel(root.workspaceToplevels))
    readonly property string resolvedLabel: OverviewService.workspaceLabel(root.workspaceAddress, root.workspaceName, root.isNewWorkspaceCard)

    property color           urgentColor: ColorsService.m3Colors.m3Red

    signal                   clicked(string workspaceAddress)
    signal                   doubleClicked(string workspaceAddress)
    signal                   hoverEntered(string workspaceAddress)
    signal                   hoverExited(string workspaceAddress)
    signal                   toplevelDragEnded(real sceneX, real sceneY)
    signal                   toplevelDragMoved(real sceneX, real sceneY)
    signal                   toplevelDragStarted(var toplevel, real sceneX, real sceneY)

    implicitHeight: 156
    implicitWidth: 220
    scale: (root.isKeyboardFocused || root.isDragOver) ? 1.04 : (root.isHovered ? 1.02 : 1.0)
    Behavior on scale {
        NAnim {
            duration: Appearance.animations.durations.small
        }
    }

    Elevation {
        level: root.elevationLevel
        radius: cardContainer.radius
    }

    StyledRect {

        anchors {
            fill: cardContainer
            margins: -3
        }

        color: "transparent"
        border.color: root.isDragOver ? Qt.alpha(ColorsService.m3Colors.m3Tertiary, 0.35) : (root.isUrgent ? Qt.alpha(root.urgentColor, 0.35) : Qt.alpha(ColorsService.m3Colors.m3Primary, 0.28))
        border.width: 3
        radius: cardContainer.radius + 3
        visible: root.isKeyboardFocused || root.isDragOver || root.isUrgent
    }

    StyledRect {
        id: cardContainer

        anchors.fill: parent
        border.color: root.cardBorderColor
        border.width: root.cardBorderWidth
        clip: true
        color: (root.isSelected || root.isKeyboardFocused) ? ColorsService.m3Colors.m3SurfaceContainerHighest : ColorsService.m3Colors.m3SurfaceContainerHigh
        radius: Appearance.rounding.small
        Behavior on border.color {
            enabled: !root.isUrgent || root.isDragOver

            CAnim {
                duration: Appearance.animations.durations.small
            }
        }
        Behavior on color {
            CAnim {
                duration: Appearance.animations.durations.small
            }
        }

        RippleMouseArea {
            id: cardMouseArea

            acceptedButtons: Qt.LeftButton
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: root.allowHover
            layerColor: ColorsService.m3Colors.m3Primary
            layerRadius: cardContainer.radius
            onClicked: root.clicked(root.workspaceAddress)
            onDoubleClicked: {
                if (!root.isNewWorkspaceCard)
                    root.doubleClicked(root.workspaceAddress);
            }
        }

        ColumnLayout {

            anchors {
                fill: parent
                margins: Appearance.padding.larger
            }

            spacing: Appearance.spacing.smaller

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    color: root.headerTextColor
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: (root.isDragOver || root.isMonitorActive || root.isKeyboardFocused || root.isUrgent) ? Font.DemiBold : Font.Medium
                    text: root.resolvedLabel
                }

                Icon {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3Tertiary
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: IconMap.arrowDownward
                    visible: root.isDragOver
                }

                Icon {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3Tertiary
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: IconMap.lock
                    visible: !root.isDragOver && root.isLockedSource
                }

                StyledRect {
                    color: root.isUrgent ? root.urgentColor : ColorsService.m3Colors.m3Primary
                    implicitHeight: 6
                    implicitWidth: 6
                    radius: 3
                    visible: !root.isNewWorkspaceCard && (root.isMonitorActive || root.isUrgent)
                }
            }

            ClippingRectangle {
                id: thumbnailBox

                Layout.fillHeight: true
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3SurfaceContainerLow
                radius: Math.max(4, Appearance.rounding.small - 4)

                Image {
                    anchors.fill: parent
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    source: (!root.isNewWorkspaceCard && root.wallpaperSource !== "") ? "file://" + root.wallpaperSource : ""
                    sourceSize: Qt.size(192, 108)
                    visible: !root.isNewWorkspaceCard && root.wallpaperSource !== ""
                }

                StyledRect {
                    anchors.fill: parent
                    color: Qt.alpha(ColorsService.m3Colors.m3Surface, 0.35)
                    visible: !root.isNewWorkspaceCard && root.wallpaperSource !== ""
                }

                Item {
                    id: miniTileContainer

                    anchors {
                        fill: parent
                        margins: Appearance.padding.small
                    }

                    visible: !root.isNewWorkspaceCard

                    Repeater {
                        model: ScriptModel {
                            objectProp: "address"
                            values: (root.workspaceToplevels ?? []).slice(0, 6)
                        }
                        delegate: ClippingRectangle {
                            id: miniTile

                            required property int      index
                            required property var      modelData

                            readonly property var      entry: DockService.entryForToplevel(modelData)
                            readonly property var      ipc: modelData?.lastIpcObject ?? null
                            readonly property bool     isDragged: root.draggedWindowAddress !== "" && root.draggedWindowAddress === (modelData?.address ?? "")
                            readonly property bool     isUrgent: HyprlandService.isToplevelUrgent(modelData)
                            readonly property var      tileMetrics: OverviewService.miniTileMetrics(ipc, index, root.monitorX, root.monitorY, root.monitorWidth, root.monitorHeight)
                            readonly property Toplevel waylandHandle: modelData?.wayland ?? null // qmllint disable

                            border.color: miniTile.isUrgent ? root.urgentColor : ((miniTileMouseArea.containsMouse && root.allowTileDrag) ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.9))
                            border.width: miniTile.isUrgent ? 2 : 1
                            color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.9)
                            height: Math.max(18, Math.round(miniTileContainer.height * tileMetrics.height))
                            opacity: miniTile.isDragged ? 0.35 : 1.0
                            radius: 4
                            width: Math.max(22, Math.round(miniTileContainer.width * tileMetrics.width))
                            x: Math.round(Math.max(0, Math.min(miniTileContainer.width - width, miniTileContainer.width * tileMetrics.x)))
                            y: Math.round(Math.max(0, Math.min(miniTileContainer.height - height, miniTileContainer.height * tileMetrics.y)))
                            Behavior on opacity {
                                NAnim {
                                    duration: Appearance.animations.durations.small
                                }
                            }

                            ScreencopyView {
                                id: miniScreencopyView

                                anchors.centerIn: parent
                                captureSource: root.captureEnabled ? miniTile.waylandHandle : null
                                constraintSize: Qt.size(Math.max(1, miniTile.width), Math.max(1, miniTile.height))
                                height: implicitHeight
                                live: Configs.overview.live
                                paintCursor: false
                                visible: hasContent
                                width: implicitWidth
                            }

                            IconImage {
                                anchors.centerIn: parent
                                backer.cache: true
                                implicitSize: Math.max(10, Math.min(18, Math.round(Math.min(miniTile.width, miniTile.height) * 0.6)))
                                source: Quickshell.iconPath(miniTile.entry?.icon ?? "", "application-x-executable")
                                visible: !miniScreencopyView.hasContent
                            }

                            MouseArea {
                                id: miniTileMouseArea

                                readonly property int dragThreshold: 8

                                property bool         dragActive: false
                                property point        pressScenePoint: Qt.point(0, 0)
                                property bool         suppressNextClick: false

                                acceptedButtons: Qt.LeftButton
                                anchors.fill: parent
                                cursorShape: dragActive ? Qt.ClosedHandCursor : (root.allowTileDrag ? Qt.OpenHandCursor : Qt.PointingHandCursor)
                                enabled: root.allowTileDrag && !root.isNewWorkspaceCard
                                hoverEnabled: root.allowHover
                                preventStealing: true
                                onCanceled: {
                                    if (!dragActive)
                                        return;
                                    dragActive = false;
                                    root.toplevelDragEnded(-1, -1);
                                }
                                onClicked: {
                                    if (suppressNextClick) {
                                        suppressNextClick = false;
                                        return;
                                    }
                                    root.clicked(root.workspaceAddress);
                                }
                                onDoubleClicked: {
                                    if (suppressNextClick) {
                                        suppressNextClick = false;
                                        return;
                                    }
                                    if (!root.isNewWorkspaceCard)
                                        root.doubleClicked(root.workspaceAddress);
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed)
                                        return;
                                    const currentScenePoint = mapToItem(null, mouse.x, mouse.y);
                                    if (!dragActive && OverviewService.hasExceededDragThreshold(currentScenePoint, pressScenePoint, dragThreshold)) {
                                        dragActive = true;
                                        root.toplevelDragStarted(miniTile.modelData, currentScenePoint.x, currentScenePoint.y);
                                    }
                                    if (dragActive)
                                        root.toplevelDragMoved(currentScenePoint.x, currentScenePoint.y);
                                }
                                onPressed: mouse => {
                                    pressScenePoint   = mapToItem(null, mouse.x, mouse.y);
                                    dragActive        = false;
                                    suppressNextClick = false;
                                }
                                onReleased: mouse => {
                                    if (!dragActive)
                                        return;
                                    const releaseScenePoint = mapToItem(null, mouse.x, mouse.y);
                                    suppressNextClick       = true;
                                    dragActive              = false;
                                    root.toplevelDragEnded(releaseScenePoint.x, releaseScenePoint.y);
                                }
                            }
                        }
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    color: root.isKeyboardFocused || root.isDragOver ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.extraLarge
                    themedIcon: IconMap.add
                    visible: root.isNewWorkspaceCard
                }
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitHeight: 4
                implicitWidth: 32

                StyledRect {
                    anchors.centerIn: parent
                    color: root.isUrgent ? root.urgentColor : ColorsService.m3Colors.m3Primary
                    height: 4
                    radius: 2
                    width: (!root.isNewWorkspaceCard && (root.isMonitorActive || root.isUrgent)) ? 28 : 0
                    Behavior on width {
                        NAnim {
                            duration: Appearance.animations.durations.small
                        }
                    }
                }
            }
        }

        HoverHandler {
            id: cardHoverHandler

            blocking: false
            enabled: root.allowHover
            onHoveredChanged: {
                if (hovered)
                    root.hoverEntered(root.workspaceAddress);
                else
                    root.hoverExited(root.workspaceAddress);
            }
        }
    }
}
