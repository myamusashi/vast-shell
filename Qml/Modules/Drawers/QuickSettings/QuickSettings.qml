pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Base
import qs.Components.Drawer
import qs.Modules.Drawers.QuickSettings.Pages
import qs.Services.QuickSettings

FocusScope {
    id: root

    required property ScreenBorder border
    required property bool         keyboardFocusMonitor
    required property ShellScreen  monitor
    required property bool         onFocusedMonitor

    readonly property rect         activeTileBounds: activeTileWidget === "" ? Qt.rect(0, 0, 0, 0) : rail.tileBounds(activeTileWidget)
    readonly property string       activeTileWidget: controller.selectedWidget !== "" ? controller.selectedWidget : controller.displayedWidget
    readonly property list<Item>   blurMaskItems: [railBody, panelClip]
    readonly property var          borderShadowCutouts: notch.borderShadowCutouts
    readonly property list<Item>   maskItems: details.popupMaskItem ? [edgeSensor, railBody, panelClip, details.popupMaskItem] : [edgeSensor, railBody, panelClip]
    readonly property list<Item>   visibleMaskItems: details.popupMaskItem ? notch.visibleMaskItems.concat([details.popupMaskItem]) : notch.visibleMaskItems

    anchors.fill: parent
    visible: controller.eligible
    Keys.onEscapePressed: event => event.accepted = controller.dismissIfOpen()

    QuickSettingsController {
        id: controller

        animatedPanelWidth: metrics.animatedPanelWidth
        edgeHovered: edgeHover.hovered
        holdingDetail: panelPress.active || details.interactionOpen
        hoveredWidget: rail.hoveredWidget
        keyboardFocusMonitor: root.keyboardFocusMonitor
        monitor: root.monitor
        onFocusedMonitor: root.onFocusedMonitor
        panelFits: metrics.panelFits
        panelHasWidth: metrics.panelWidth > 0
        panelHovered: panelHover.hovered
        railHovered: railHover.hovered
        onOverlaysDismissalRequested: details.dismissOverlays()
    }

    QuickSettingsMetrics {
        id: metrics

        eligible: controller.eligible
        hole: root.border.holeBounds
        panelAnchorY: root.activeTileBounds.height > 0 ? railBody.y + rail.y + root.activeTileBounds.y + root.activeTileBounds.height / 2 : hole.top + panelMargin
        panelCloseHeight: root.activeTileBounds.height
        panelCloseTop: root.activeTileBounds.height > 0 ? railBody.y + rail.y + root.activeTileBounds.y : 0
        panelContentHeight: details.implicitHeight
        panelOpen: controller.selectedWidget !== ""
        railContentHeight: rail.implicitHeight
        railOpen: controller.railOpen
    }

    Item {
        id: edgeSensor

        height: metrics.railHeight
        visible: controller.hasTiledToplevel && width > 0 && height > 0
        width: metrics.edgeSensorWidth
        y: metrics.railTop
        z: -1

        HoverHandler {
            id: edgeHover

            enabled: edgeSensor.visible
        }

        TapHandler {
            acceptedDevices: PointerDevice.TouchScreen
            enabled: edgeSensor.visible && !controller.railOpen
            onTapped: controller.open()
        }
    }

    QuickSettingsNotch {
        id: notch

        anchors.fill: parent
        border: root.border
        filletRadius: metrics.railFillet
        panelBounds: metrics.panelBounds
        railBounds: metrics.railBounds
    }

    FocusCage {
        id: railBody

        active: visible && controller.keyboardActive
        clip: true
        defaultFocus: rail.firstTile
        height: metrics.railHeight
        owner: root.keyboardFocusMonitor ? "quickSettings" : ""
        visible: width > 0 && height > 0
        width: metrics.railWidth
        x: metrics.railLeft
        y: metrics.railTop

        HoverHandler {
            id: railHover

            enabled: railBody.visible
        }

        QuickSettingsRail {
            id: rail

            activeWidget: controller.selectedWidget
            height: railBody.height - y * 2
            width: metrics.preferredRailWidth - x * 2
            x: Math.min(metrics.railPadding, metrics.preferredRailWidth / 2)
            y: Math.min(metrics.railPadding, railBody.height / 2)
            onWidgetClicked: widget => controller.activateWidget(widget)
        }
    }

    Item {
        id: panelClip

        clip: true
        enabled: controller.selectedWidget !== ""
        height: metrics.panelHeight
        visible: width > 0 && height > 0
        width: metrics.panelWidth
        x: metrics.panelLeft
        y: metrics.panelTop

        HoverHandler {
            id: panelHover
        }

        PointHandler {
            id: panelPress
        }

        QuickSettingsDetails {
            id: details

            height: panelClip.height
            maximumHeight: metrics.maximumPanelHeight
            revealed: metrics.panelRevealed
            widget: controller.displayedWidget
            width: metrics.preferredPanelWidth
        }
    }
}
