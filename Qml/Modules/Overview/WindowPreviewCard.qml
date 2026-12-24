pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    required property bool     allowHover
    required property bool     captureEnabled
    required property int      cardIndex
    required property real     cardHeight
    required property real     cardWidth
    required property bool     isDragged
    required property bool     isHovered
    required property bool     isKeyboardFocused
    required property bool     isLocked
    required property var      toplevel

    readonly property color    cardBorderColor: {
        if (root.isLocked)
            return ColorsService.m3Colors.m3Tertiary;
        if (root.isUrgent)
            return root.urgentColor;
        if (root.isKeyboardFocused)
            return ColorsService.m3Colors.m3Primary;
        if (root.isHovered)
            return ColorsService.m3Colors.m3Outline;
        return ColorsService.m3Colors.m3OutlineVariant;
    }
    readonly property var      desktopEntry: DockService.entryForToplevel(root.toplevel)
    readonly property color    headerBackgroundColor: {
        if (root.isLocked)
            return Qt.alpha(ColorsService.m3Colors.m3Tertiary, 0.24);
        if (root.isUrgent)
            return Qt.alpha(root.urgentColor, 0.24);
        if (root.isKeyboardFocused)
            return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.2);
        return ColorsService.m3Colors.m3SurfaceContainerHighest;
    }
    readonly property string   iconPath: Quickshell.iconPath(desktopEntry?.icon ?? "", "application-x-executable")
    readonly property bool     isUrgent: HyprlandService.isToplevelUrgent(root.toplevel)
    readonly property Toplevel waylandHandle: root.toplevel?.wayland ?? null // qmllint disable
    readonly property string   windowAddress: root.toplevel?.address ?? ""
    readonly property string   windowTitle: root.toplevel?.title ?? root.toplevel?.lastIpcObject?.title ?? ""

    property bool              dragging: false
    property color             urgentColor: ColorsService.m3Colors.m3Red

    signal                     activated(var toplevel)
    signal                     closeRequested(var toplevel)
    signal                     dragEnded(real sceneX, real sceneY)
    signal                     dragMoved(real sceneX, real sceneY)
    signal                     dragStarted(var toplevel, real sceneX, real sceneY, real cardWidth, real cardHeight)
    signal                     hoverEntered(string windowAddress, int cardIndex)
    signal                     hoverExited(string windowAddress)
    signal                     lockToggled(var toplevel, int cardIndex)

    implicitHeight: root.cardHeight
    implicitWidth: root.cardWidth
    opacity: root.isDragged ? 0.35 : 1.0
    scale: root.isLocked ? 1.03 : (root.isKeyboardFocused ? 1.02 : (root.isHovered ? 1.01 : 1.0))
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
    Behavior on scale {
        NAnim {
            duration: Appearance.animations.durations.small
        }
    }

    Elevation {
        level: (root.isLocked || root.isKeyboardFocused || root.isUrgent) ? 3 : (root.isHovered ? 2 : 1)
        radius: cardSurface.radius
    }

    StyledRect {

        anchors {
            fill: cardSurface
            margins: -3
        }

        border.color: root.isLocked ? Qt.alpha(ColorsService.m3Colors.m3Tertiary, 0.35) : Qt.alpha(root.urgentColor, 0.35)
        border.width: 3
        color: "transparent"
        radius: cardSurface.radius + 3
        visible: root.isLocked || root.isUrgent
    }

    ClippingRectangle {
        id: cardSurface

        anchors.fill: parent
        border.color: root.cardBorderColor
        border.width: (root.isLocked || root.isKeyboardFocused || root.isUrgent) ? 2 : 1
        color: ColorsService.m3Colors.m3SurfaceContainerHigh
        radius: Appearance.rounding.normal
        Behavior on border.color {
            enabled: !root.isUrgent || root.isLocked

            CAnim {
                duration: Appearance.animations.durations.small
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            StyledRect {
                id: headerBar

                Layout.fillWidth: true
                Layout.preferredHeight: 34
                color: root.headerBackgroundColor
                radius: 0

                RowLayout {

                    anchors {
                        fill: parent
                        leftMargin: Appearance.padding.normal
                        rightMargin: Appearance.padding.small
                    }

                    spacing: Appearance.spacing.small

                    IconImage {
                        Layout.alignment: Qt.AlignVCenter
                        backer.cache: true
                        implicitSize: 18
                        source: root.iconPath
                    }

                    StyledText {
                        id: titleText

                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.Medium
                        text: root.windowTitle

                        Tooltip {
                            anchorItem: titleText
                            enabled: titleText.truncated && !root.dragging && !root.isDragged
                            text: root.windowTitle
                        }
                    }

                    StyledRect {
                        Layout.alignment: Qt.AlignVCenter
                        color: root.urgentColor
                        implicitHeight: 6
                        implicitWidth: 6
                        radius: 3
                        visible: root.isUrgent
                    }

                    StyledRect {
                        id: lockButton

                        readonly property color  buttonColor: {
                            if (root.isLocked)
                                return ColorsService.m3Colors.m3TertiaryContainer;
                            if (lockArea.containsMouse)
                                return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.16);
                            return "transparent";
                        }
                        readonly property color  iconColor: {
                            if (root.isLocked)
                                return ColorsService.m3Colors.m3OnTertiaryContainer;
                            if (lockArea.containsMouse)
                                return ColorsService.m3Colors.m3Primary;
                            return ColorsService.m3Colors.m3OnSurfaceVariant;
                        }
                        readonly property string tooltipText: {
                            if (root.isLocked)
                                return qsTr("Unlock window (Space / Esc)");
                            return qsTr("Lock window to move to another workspace (Space / M)");
                        }

                        Layout.alignment: Qt.AlignVCenter
                        color: lockButton.buttonColor
                        implicitHeight: 24
                        implicitWidth: root.isLocked ? (lockRow.implicitWidth + Appearance.padding.normal * 2) : 24
                        radius: Appearance.rounding.full
                        visible: root.isLocked || root.isKeyboardFocused || root.isHovered

                        RowLayout {
                            id: lockRow

                            anchors.centerIn: parent
                            spacing: 4

                            Icon {
                                Layout.alignment: Qt.AlignVCenter
                                color: lockButton.iconColor
                                font.pixelSize: Appearance.fonts.size.normal
                                themedIcon: root.isLocked ? IconMap.lock : IconMap.lockOpenRight
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                color: ColorsService.m3Colors.m3OnTertiaryContainer
                                font.pixelSize: Appearance.fonts.size.small - 1
                                font.weight: Font.DemiBold
                                text: qsTr("Locked")
                                visible: root.isLocked
                            }
                        }

                        RippleMouseArea {
                            id: lockArea

                            acceptedButtons: Qt.LeftButton
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            layerColor: root.isLocked ? ColorsService.m3Colors.m3Tertiary : ColorsService.m3Colors.m3Primary
                            layerRadius: lockButton.radius
                            onClicked: root.lockToggled(root.toplevel, root.cardIndex)
                        }

                        Tooltip {
                            anchorItem: lockButton
                            enabled: !root.dragging && !root.isDragged
                            text: lockButton.tooltipText
                        }
                    }

                    StyledRect {
                        id: closeButton

                        Layout.alignment: Qt.AlignVCenter
                        color: closeArea.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Error, 0.2) : "transparent"
                        implicitHeight: 24
                        implicitWidth: 24
                        radius: Appearance.rounding.full

                        Icon {
                            anchors.centerIn: parent
                            color: closeArea.containsMouse ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.large
                            themedIcon: IconMap.close
                        }

                        RippleMouseArea {
                            id: closeArea

                            acceptedButtons: Qt.LeftButton
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            layerColor: ColorsService.m3Colors.m3Error
                            layerRadius: closeButton.radius
                            onClicked: root.closeRequested(root.toplevel)
                        }

                        Tooltip {
                            anchorItem: closeButton
                            enabled: !root.dragging && !root.isDragged
                            text: qsTr("Close window")
                        }
                    }
                }
            }

            Item {
                id: previewArea

                Layout.fillHeight: true
                Layout.fillWidth: true
                clip: true

                ScreencopyView {
                    id: screencopyView

                    anchors.centerIn: parent
                    captureSource: root.captureEnabled ? root.waylandHandle : null
                    constraintSize: Qt.size(Math.max(1, previewArea.width - Appearance.padding.small * 2), Math.max(1, previewArea.height - Appearance.padding.small * 2))
                    height: implicitHeight
                    live: Configs.overview.live
                    paintCursor: false
                    visible: hasContent
                    width: implicitWidth
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Appearance.spacing.small
                    visible: !screencopyView.hasContent
                    width: Math.max(0, previewArea.width - Appearance.padding.large * 2)

                    IconImage {
                        Layout.alignment: Qt.AlignHCenter
                        backer.cache: true
                        implicitSize: 48
                        source: root.iconPath
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        horizontalAlignment: Text.AlignHCenter
                        text: root.windowTitle
                    }
                }

                RippleMouseArea {
                    id: cardMouseArea

                    readonly property int dragThreshold: 8

                    property bool         dragActive: false
                    property point        pressScenePoint: Qt.point(0, 0)
                    property bool         suppressNextClick: false

                    acceptedButtons: Qt.LeftButton
                    anchors.fill: parent
                    cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    hoverEnabled: false
                    layerRadius: 0
                    onCanceled: {
                        if (!dragActive)
                            return;
                        dragActive    = false;
                        root.dragging = false;
                        root.dragEnded(-1, -1);
                    }
                    onClicked: {
                        if (suppressNextClick) {
                            suppressNextClick = false;
                            return;
                        }
                        root.activated(root.toplevel);
                    }
                    onPositionChanged: mouse => {
                        if (!pressed)
                            return;
                        const currentScenePoint = mapToItem(null, mouse.x, mouse.y);
                        if (!dragActive && OverviewService.hasExceededDragThreshold(currentScenePoint, pressScenePoint, dragThreshold)) {
                            dragActive    = true;
                            root.dragging = true;
                            root.dragStarted(root.toplevel, currentScenePoint.x, currentScenePoint.y, root.cardWidth, root.cardHeight);
                        }
                        if (dragActive)
                            root.dragMoved(currentScenePoint.x, currentScenePoint.y);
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
                        root.dragging           = false;
                        root.dragEnded(releaseScenePoint.x, releaseScenePoint.y);
                    }
                }

                StyledRect {

                    anchors {
                        bottom: parent.bottom
                        bottomMargin: Appearance.margin.normal
                        horizontalCenter: parent.horizontalCenter
                    }

                    border.color: Qt.alpha(ColorsService.m3Colors.m3Tertiary, 0.7)
                    border.width: 1
                    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.92)
                    implicitHeight: lockedOverlayRow.implicitHeight + Appearance.padding.small * 2
                    implicitWidth: lockedOverlayRow.implicitWidth + Appearance.padding.normal * 2
                    radius: Appearance.rounding.full
                    visible: root.isLocked
                    z: 2

                    RowLayout {
                        id: lockedOverlayRow

                        anchors.centerIn: parent
                        spacing: Appearance.spacing.small

                        Icon {
                            Layout.alignment: Qt.AlignVCenter
                            color: ColorsService.m3Colors.m3Tertiary
                            font.pixelSize: Appearance.fonts.size.normal
                            themedIcon: IconMap.lock
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignVCenter
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.Medium
                            text: qsTr("Move to workspace")
                        }
                    }
                }
            }
        }
    }

    HoverHandler {
        blocking: false
        enabled: root.allowHover
        onHoveredChanged: {
            if (hovered)
                root.hoverEntered(root.windowAddress, root.cardIndex);
            else
                root.hoverExited(root.windowAddress);
        }
    }
}
