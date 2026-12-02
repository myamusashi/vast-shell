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

WrapperRectangle {
    id: root

    readonly property bool shouldBeActive: Configs.clipboard.enabled && FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && GlobalStates.isClipboardOpen // qmllint disable

    anchors.centerIn: parent
    clip: true
    color: GlobalStates.drawerColors
    implicitHeight: (Configs.clipboard.enabled && GlobalStates.isClipboardOpen) ? Configs.clipboard.height : 0
    implicitWidth: ClipboardServices.uiState.listWidth + (Configs.clipboard.enablePreview ? (ClipboardServices.uiState.previewWidth + Appearance.spacing.small * 2) : 0)
    radius: Appearance.rounding.normal
    visible: Configs.clipboard.enabled && FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && implicitHeight > 0 // qmllint disable
    Behavior on implicitHeight {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Loader {
        active: root.shouldBeActive || root.visible
        asynchronous: true
        height: Configs.clipboard.height
        width: root.implicitWidth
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
