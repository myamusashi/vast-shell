pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    required property ShellScreen screen

    readonly property int         effectiveIconSlot: DockService.effectiveIconSlot
    readonly property bool        hasUrgentToplevel: HyprlandService.hasAnyUrgentToplevel

    property var                  parentWindow: null

    anchors {
        fill: parent
        leftMargin: Appearance.margin.small
        rightMargin: Appearance.margin.small
    }

    UrgentColorPulse {
        id: urgentPulse

        running: root.hasUrgentToplevel
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: pinnedTrack

            readonly property bool isDragging: draggingIndex >= 0
            readonly property real slotStep: slotWidth + Appearance.spacing.small
            readonly property real slotWidth: root.effectiveIconSlot + Appearance.spacing.small * 2

            property string        draggedEntryId: ""
            property real          draggedX: 0
            property int           draggingIndex: -1
            property real          dragStartX: 0
            property int           hoverIndex: -1

            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
            Layout.fillWidth: false
            Layout.minimumWidth: 0
            Layout.preferredWidth: implicitWidth
            clip: !isDragging
            implicitHeight: slotWidth
            implicitWidth: DockService.pinnedContentWidth

            Repeater {
                model: ScriptModel {
                    objectProp: "id"
                    values: DockService.pinnedEntries
                }
                delegate: DockIcon {
                    id: pinnedIcon

                    required property int  index
                    required property var  modelData

                    readonly property bool isDragged: pinnedTrack.isDragging && pinnedTrack.draggingIndex === index
                    readonly property int  visualIndex: {
                        if (!pinnedTrack.isDragging || isDragged)
                            return index;
                        if (pinnedTrack.draggingIndex < pinnedTrack.hoverIndex && index > pinnedTrack.draggingIndex && index <= pinnedTrack.hoverIndex)
                            return index - 1;
                        if (pinnedTrack.draggingIndex > pinnedTrack.hoverIndex && index >= pinnedTrack.hoverIndex && index < pinnedTrack.draggingIndex)
                            return index + 1;
                        return index;
                    }

                    draggable: true
                    entry: modelData
                    entryId: modelData.id
                    iconSlot: root.effectiveIconSlot
                    isPinned: true
                    toplevel: null
                    urgentColor: urgentPulse.color
                    x: isDragged ? pinnedTrack.draggedX : visualIndex * pinnedTrack.slotStep
                    y: 0
                    Behavior on x {
                        enabled: !pinnedIcon.isDragged

                        NAnim {
                            duration: Appearance.animations.durations.small
                        }
                    }
                    onActivated: DockService.activatePinned(modelData)
                    onContextMenuRequested: (anchorX, anchorY) => {
                        dockPreview.closePopup();
                        dockContextMenu.openAt(anchorX, anchorY, modelData, null);
                    }
                    onDragStarted: {
                        dockPreview.closePopup();
                        pinnedTrack.draggingIndex  = index;
                        pinnedTrack.hoverIndex     = index;
                        pinnedTrack.dragStartX     = index * pinnedTrack.slotStep;
                        pinnedTrack.draggedX       = pinnedTrack.dragStartX;
                        pinnedTrack.draggedEntryId = entryId;
                    }
                    onDragMoved: deltaX => {
                        const maxX             = Math.max(0, pinnedTrack.width - width);
                        pinnedTrack.draggedX   = Math.max(0, Math.min(maxX, pinnedTrack.dragStartX + deltaX));
                        const centerIndex      = Math.floor((pinnedTrack.draggedX + width / 2) / pinnedTrack.slotStep);
                        pinnedTrack.hoverIndex = Math.max(0, Math.min(DockService.pinnedEntries.length - 1, centerIndex));
                    }
                    onDragEnded: {
                        const targetIndex          = pinnedTrack.hoverIndex;
                        const movedId              = pinnedTrack.draggedEntryId;
                        pinnedTrack.draggingIndex  = -1;
                        pinnedTrack.hoverIndex     = -1;
                        pinnedTrack.draggedEntryId = "";
                        if (targetIndex >= 0 && movedId !== "")
                            DockService.reorderPinned(movedId, targetIndex);
                    }
                    onHoverEntered: {
                        if (pinnedTrack.isDragging)
                            return;
                        const point = mapToItem(null, 0, 0);
                        dockPreview.showForIcon(entryId, Math.round(point.x), Math.round(point.y), Math.round(width), Math.round(height));
                    }
                    onHoverExited: dockPreview.iconExited(entryId)
                }
            }
        }

        Rectangle {
            implicitHeight: parent.height
            implicitWidth: 1
            color: ColorsService.m3Colors.m3OutlineVariant
            Layout.minimumWidth: 1
            Layout.preferredWidth: 1
        }

        Row {
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
            Layout.minimumWidth: 0
            Layout.preferredWidth: implicitWidth
            clip: true
            spacing: Appearance.spacing.small

            Repeater {
                model: ScriptModel {
                    objectProp: "address"
                    values: DockService.activeToplevels
                }
                delegate: DockIcon {
                    required property var modelData

                    readonly property var toplevelEntry: DockService.entryForToplevel(modelData)

                    entryId: toplevelEntry?.id ?? ""
                    entry: toplevelEntry
                    toplevel: modelData
                    iconSlot: root.effectiveIconSlot
                    urgentColor: urgentPulse.color
                    onActivated: DockService.focusToplevel(modelData)
                    onContextMenuRequested: (anchorX, anchorY) => {
                        dockPreview.closePopup();
                        dockContextMenu.openAt(anchorX, anchorY, toplevelEntry, modelData);
                    }
                    onHoverEntered: {
                        const point = mapToItem(null, 0, 0);
                        dockPreview.showForIcon(entryId, Math.round(point.x), Math.round(point.y), Math.round(width), Math.round(height));
                    }
                    onHoverExited: dockPreview.iconExited(entryId)
                }
            }
        }

        Rectangle {
            implicitHeight: parent.height
            implicitWidth: 1
            color: ColorsService.m3Colors.m3OutlineVariant
            Layout.minimumWidth: 1
            Layout.preferredWidth: 1
        }

        Item {
            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: false
            Layout.minimumWidth: implicitWidth
            Layout.preferredWidth: implicitWidth
            implicitHeight: root.effectiveIconSlot + Appearance.spacing.small * 2
            implicitWidth: root.effectiveIconSlot + Appearance.spacing.small * 2

            Icon {
                id: launcherIcon

                anchors.centerIn: parent
                color: GlobalStates.isLauncherOpen ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.extraLarge
                themedIcon: IconMap.apps

                RippleMouseArea {
                    cursorShape: Qt.PointingHandCursor
                    onClicked: GlobalStates.togglePanel("launcher")
                }

                Tooltip {
                    anchorItem: launcherIcon
                    position: Edges.Top
                    text: GlobalStates.isLauncherOpen ? qsTr("Close Launcher") : qsTr("App Launcher")
                }
            }
        }
    }

    DockContextMenu {
        id: dockContextMenu

        screen: root.screen
    }

    DockPreview {
        id: dockPreview

        parentWindow: root.parentWindow
    }
}
