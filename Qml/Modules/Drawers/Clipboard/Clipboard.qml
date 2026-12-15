pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import Vast.Clipboard

import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Components.Base
import qs.Components.Dialog

Item {
    id: root

    readonly property int        maxHoleHeight: Math.max(260, Math.floor((parent?.holeHeight ?? (parent ? parent.height : 700)) - GlobalStates.reservedBottomSpace - Appearance.margin.large * 2)) // qmllint disable missing-property
    readonly property int        maxHoleWidth: Math.max(280, Math.floor((parent?.holeWidth ?? (parent ? parent.width : 640)) - Appearance.margin.large * 2)) // qmllint disable missing-property
    readonly property real       parentHoleHeight: parent?.holeHeight ?? (parent ? parent.height : 0) // qmllint disable missing-property
    readonly property real       parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real       parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real       parentTopInset: parent?.topInset ?? 0 // qmllint disable missing-property
    readonly property bool       shouldBeActive: Configs.clipboard.enabled && FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && GlobalStates.isClipboardOpen // qmllint disable
    readonly property int        targetHeight: Math.min(maxHoleHeight, Math.round(Configs.clipboard.height))
    readonly property int        targetWidth: Math.min(maxHoleWidth, Math.round(ClipboardServices.uiState.listWidth + (Configs.clipboard.enablePreview ? (ClipboardServices.uiState.previewWidth + Appearance.spacing.small * 2 + 1) : 0)))
    readonly property list<Item> visibleMaskItems: [root, elevation.shadowItem]

    implicitHeight: (Configs.clipboard.enabled && GlobalStates.isClipboardOpen) ? targetHeight : 0
    implicitWidth: targetWidth
    visible: Configs.clipboard.enabled && FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && implicitHeight > 0 // qmllint disable
    x: Math.round(parentLeftInset + (parentHoleWidth - width) / 2)
    y: Math.round(parentTopInset + (Math.max(0, parentHoleHeight - GlobalStates.reservedBottomSpace) - height) / 2)
    Behavior on implicitHeight {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Elevation {
        id: elevation

        level: 3
        radius: Appearance.rounding.normal
    }

    WrapperRectangle {
        anchors.fill: parent
        clip: true
        color: GlobalStates.drawerColors
        radius: Appearance.rounding.normal

        Loader {
            active: root.shouldBeActive || root.visible
            asynchronous: true
            height: root.targetHeight
            width: root.targetWidth
            onActiveChanged: {
                if (!active) {
                    ClipboardManager.model.clearSearchIndex();
                    GlobalStates.requestGc();
                }
            }

            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
            }

            sourceComponent: FocusCage {
                active: Configs.clipboard.enabled && GlobalStates.isClipboardOpen && GlobalStates.keyboardFocusOwner === "clipboard"
                anchors.fill: parent
                defaultFocus: content.defaultFocusItem
                owner: "clipboard"

                Content {
                    id: content

                    anchors.fill: parent
                    uiState: ClipboardServices.uiState
                }
            }
        }
    }

    ConfirmDialog {
        id: deleteConfirmation

        active: ClipboardServices.uiState.isDeletePending
        bodyText: {
            const count = ClipboardServices.uiState.pendingDeleteIds.length;
            if (count <= 1)
                return qsTr("Delete this entry? This cannot be undone.");
            return qsTr("Delete %1 entries? This cannot be undone.").arg(count);
        }
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Delete")
        title: qsTr("Clipboard")
        onActiveChanged: {
            if (!active && panelWindow.needFocusKeyboard) // qmllint disable
                panelWindow.reclaimKeyboardFocus(); // qmllint disable
        }
        onAccepted: ClipboardServices.uiState.confirmDelete()
        onRejected: ClipboardServices.uiState.cancelDelete()
    }
}
