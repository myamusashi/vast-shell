pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Modules.Drawers.Dashboard
import qs.Modules.Drawers.Notifications
import qs.Services.Bar
import qs.Widgets.Bar
import qs.Widgets.Bar.Audio
import qs.Widgets.Bar.Mpris
import qs.Widgets.Bar.Privacy
import qs.Widgets.Bar.Record
import qs.Widgets.Bar.Tray
import qs.Widgets.Bar.Workspace

Item {
    id: root

    required property real activeCornerRadius
    required property var  controller
    required property real maxPanelHeight
    required property real maxPanelWidth
    required property var  metrics
    required property bool revealed

    readonly property real notifContentHeight: notifSlot.loaderItem ? notifSlot.loaderItem.contentHeight : 0 // qmllint disable missing-property
    readonly property real privacyContentHeight: privacySlot.loaderItem ? privacySlot.loaderItem.contentHeight : 0 // qmllint disable missing-property
    readonly property real trayContentHeight: traySlot.loaderItem ? traySlot.loaderItem.contentHeight : 0 // qmllint disable missing-property
    readonly property real workspaceBoardHeight: workspaceState.boardHeight
    readonly property real workspaceBoardWidth: workspaceState.boardWidth

    opacity: root.revealed ? 1 : 0
    visible: root.controller.displayedPanel !== "" || dashboardSlot.visible || notifCenterSlot.visible || traySlot.visible || notifSlot.visible || mprisSlot.visible || privacySlot.visible || recordSlot.visible || systemUsageSlot.visible || workspaceSlot.visible || audioSlot.visible
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.expressiveFastEffects
        }
    }

    Connections {

        function onDisplayedPanelChanged(): void {
            if (root.controller.displayedPanel !== "workspace")
                workspaceState.reset();
        }

        target: root.controller
    }

    WorkspacePreviewState {
        id: workspaceState

        maxAvailableHeight: Math.max(160, root.maxPanelHeight)
        maxAvailableWidth: Math.max(160, root.maxPanelWidth)
        toplevels: root.controller.workspaceToplevels
    }

    HoverHandler {
        enabled: root.controller.displayedPanel !== ""
        onHoveredChanged: root.controller.setBodyHovered(hovered)
    }

    NotchPanelSlot {
        id: audioSlot

        isCurrent: root.controller.displayedPanel === "audio"
        slotHeight: root.metrics.panelHeightFor("audio")
        slotWidth: root.metrics.panelWidthFor("audio")
        sourceComponent: AudioPreviewContent {}
    }

    NotchPanelSlot {
        id: dashboardSlot

        asynchronous: true
        isCurrent: root.controller.displayedPanel === "dashboard"
        slotHeight: root.metrics.panelHeightFor("dashboard")
        slotWidth: root.metrics.panelWidthFor("dashboard")
        sourceComponent: DashboardContent {

            anchors {
                fill: parent
                margins: Appearance.margin.normal
            }

            compactCalendar: dashboardSlot.height < 450
        }
    }

    NotchPanelSlot {
        id: notifCenterSlot

        asynchronous: true
        isCurrent: root.controller.displayedPanel === "notificationCenter"
        slotHeight: root.metrics.panelHeightFor("notificationCenter")
        slotWidth: root.metrics.panelWidthFor("notificationCenter")
        sourceComponent: NotificationCenterContent {

            anchors {
                fill: parent
                margins: Appearance.margin.normal
            }
        }
    }

    NotchPanelSlot {
        id: traySlot

        isCurrent: root.controller.displayedPanel === "tray"
        slotHeight: root.metrics.panelHeightFor("tray")
        slotWidth: root.metrics.panelWidthFor("tray")
        sourceComponent: TrayMenuContent {
            activeMenu: root.controller.trayMenu
            anchors.fill: parent
            maxHeight: Math.min(BarPanelSizing.trayMenuMaxHeight, root.maxPanelHeight)
            onEntryActivated: root.controller.closeHoverImmediately()
        }
    }

    NotchPanelSlot {
        id: notifSlot

        isCurrent: root.controller.displayedPanel === "notifications"
        slotHeight: root.metrics.panelHeightFor("notifications")
        slotWidth: root.metrics.panelWidthFor("notifications")
        sourceComponent: Item {
            readonly property real contentHeight: notifList.contentHeight

            anchors.fill: parent

            NotificationPopupList {
                id: notifList

                anchors {
                    fill: parent
                    margins: Appearance.margin.normal
                }

                centered: true
            }
        }
    }

    NotchPanelSlot {
        id: mprisSlot

        isCurrent: root.controller.displayedPanel === "mpris"
        slotHeight: root.metrics.panelHeightFor("mpris")
        slotWidth: root.metrics.panelWidthFor("mpris")
        sourceComponent: MprisPreviewContent {
            active: root.controller.activePanel === "mpris"
            anchors.fill: parent
            bottomCornerRadius: root.activeCornerRadius
        }
    }

    NotchPanelSlot {
        id: privacySlot

        isCurrent: root.controller.displayedPanel === "privacy"
        slotHeight: root.metrics.panelHeightFor("privacy")
        slotWidth: root.metrics.panelWidthFor("privacy")
        sourceComponent: PrivacyPreviewContent {
            anchors.fill: parent
        }
    }

    NotchPanelSlot {
        id: recordSlot

        isCurrent: root.controller.displayedPanel === "record"
        slotHeight: root.metrics.panelHeightFor("record")
        slotWidth: root.metrics.panelWidthFor("record")
        sourceComponent: RecordPreviewContent {
            active: root.controller.activePanel === "record"
            anchors.fill: parent
            bottomCornerRadius: root.activeCornerRadius
        }
    }

    NotchPanelSlot {
        id: systemUsageSlot

        isCurrent: root.controller.displayedPanel === "systemUsage"
        slotHeight: root.metrics.panelHeightFor("systemUsage")
        slotWidth: root.metrics.panelWidthFor("systemUsage")
        sourceComponent: SystemUsagePreviewContent {
            active: root.controller.activePanel === "systemUsage"
            anchors.fill: parent
        }
    }

    NotchPanelSlot {
        id: workspaceSlot

        isCurrent: root.controller.displayedPanel === "workspace"
        slotHeight: workspaceState.boardHeight
        slotWidth: workspaceState.boardWidth
        sourceComponent: WorkspacePreviewContent {
            anchors.fill: parent
            captureActive: root.controller.displayedPanel === "workspace"
            previewState: workspaceState
            onCellActivated: root.controller.closeHoverImmediately()
            onPointerInsideChanged: inside => root.controller.setBodyHovered(inside)
        }
    }
}
