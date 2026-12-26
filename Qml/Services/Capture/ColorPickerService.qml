pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Vast.Capture

import qs.Core.Configs
import qs.Core.States
import qs.Modules.ColorPicker
import qs.Services.Notifications

Singleton {
    id: root

    readonly property var    history: pickerController.history
    readonly property bool   isOpen: pickerOverlay.isOpen
    readonly property string latestColorFormatted: pickerController.latestColorFormatted
    readonly property string latestColorHex: pickerController.latestColorHex

    function                 close(): void {
        openDelayTimer.stop();
        openDelayTimer.pendingFormat = "";
        pickerOverlay.close();
    }

    function                 copyHistoryColor(index: int): void {
        pickerController.recopyHistoryEntry(index);
    }

    function                 copyHistoryColorAsFormat(index: int, formatKey: string): void {
        pickerController.copyHistoryEntryAsFormat(index, formatKey);
    }

    function                 open(formatOverride: string): void {
        openWithDelay(formatOverride || "", 0);
    }

    function                 openFromQuickSettings(): void {
        GlobalStates.closePanel("quickSettings");
        openWithDelay("", Appearance.animations.durations.small + 80);
    }

    function                 openWithDelay(formatOverride: string, delayMs: int): void {
        if (GlobalStates.isColorPickerOpen || GlobalStates.isScreenshotSelectionOpen || GlobalStates.isSelectionOpen)
            return;

        openDelayTimer.stop();
        if (Quickshell.screens.length === 0) {
            DesktopNotifyService.sendNotification(qsTr("Color Picker Failed"), qsTr("No screen found."), "critical", "dialog-error", qsTr("Color Picker"), []);
            return;
        }

        let effectiveDelay = Math.max(0, delayMs);
        if (GlobalStates.isRecordingPanelOpen) {
            GlobalStates.isRecordingPanelOpen = false;
            effectiveDelay                    = Math.max(effectiveDelay, Appearance.animations.durations.expressiveDefaultSpatial + 50);
        }

        if (effectiveDelay > 0) {
            openDelayTimer.pendingFormat = formatOverride || "";
            openDelayTimer.interval      = effectiveDelay;
            openDelayTimer.restart();
            return;
        }

        pickerOverlay.open(formatOverride || "");
    }

    ClipboardTextWriter {
        id: clipboardWriter

        onFailed: reason => DesktopNotifyService.sendNotification(qsTr("Color Picker Failed"), reason, "critical", "dialog-error", qsTr("Color Picker"), [])
    }

    ColorPickerController {
        id: pickerController

        onColorPicked: (formatted, hex, color) => clipboardWriter.copy(formatted)
        onNotificationReady: (formatted, hex, swatchPath) => DesktopNotifyService.sendNotification(qsTr("Color Copied"), formatted, "normal", swatchPath, qsTr("Color Picker"), [])
    }

    ColorPickerOverlay {
        id: pickerOverlay

        controller: pickerController
        onFailed: reason => DesktopNotifyService.sendNotification(qsTr("Color Picker Failed"), reason, "critical", "dialog-error", qsTr("Color Picker"), [])
    }

    Timer {
        id: openDelayTimer

        property string pendingFormat: ""

        repeat: false
        onTriggered: {
            const fmt     = pendingFormat;
            pendingFormat = "";
            pickerOverlay.open(fmt);
        }
    }

    IpcHandler {

        function close(): void {
            root.close();
        }

        function pick(format: string): void {
            root.open(format);
        }

        target: "colorPicker"
    }

    // qmllint disable
    GlobalShortcut {
        name: "colorPicker"
        onPressed: root.open("")
    }
    // qmllint enable
}
