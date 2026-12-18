pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Vast.KdeConnect

import qs.Services.KdeConnect

Scope {
    id: root

    readonly property int fileIntervalMs: 3000

    property int          currentState: KdeConnectTransferController.State.Idle
    property int          cursor: 0
    property var          droppedFiles: []
    property int          failedCount: 0
    property int          failure: KdeConnectTransferController.Failure.None
    property bool         handoffPending: false
    property int          maxPercent: 0

    enum Failure {
        None,
        Unreachable,
        Missing,
        Unreadable
    }
    enum Outcome {
        Sent,
        Partial,
        Cancelled,
        Interrupted,
        Failed
    }
    enum State {
        Idle,
        Dragging,
        FilesDropped,
        SelectingDevice,
        ConfirmDevice,
        Transferring,
        Completed
    }

    // A small file finishes before its transfer window ever appears, so fall back to
    // a minimum span. Presentation only: it never changes the verdict.
    readonly property int minDwellMs: 1500
    readonly property int notSentCount: totalCount - sentCount - failedCount
    readonly property int outcome: {
        if (root.stopped && root.sentCount === 0)
            return KdeConnectTransferController.Outcome.Cancelled;
        if (root.stopped && root.notSentCount > 0)
            return KdeConnectTransferController.Outcome.Partial;
        // The window closed below 100%: the transfer ended early, which is not the
        // same claim as "handed off and finished".
        if (root.sawTransfer && root.maxPercent < 100)
            return KdeConnectTransferController.Outcome.Interrupted;
        if (root.sentCount === root.totalCount)
            return KdeConnectTransferController.Outcome.Sent;
        return KdeConnectTransferController.Outcome.Failed;
    }

    property bool         sawTransfer: false
    property var          selectedDevice: null
    property int          sentCount: 0

    // Grace period for a transfer window whose percentage has stopped climbing.
    readonly property int stallMs: 5000
    readonly property int totalCount: droppedFiles.length
    readonly property int transferDwell: Math.max(minDwellMs, totalCount * fileIntervalMs)

    property bool         stopped: false
    property bool         watchingTransfer: false

    function              acceptDroppedFiles(files) {
        if (!files || files.length === 0)
            return;
        if (currentState !== KdeConnectTransferController.State.Idle && currentState !== KdeConnectTransferController.State.FilesDropped)
            return;
        droppedFiles = droppedFiles.concat(files);
        currentState = KdeConnectTransferController.State.FilesDropped;
    }

    function              beginObservation() {
        root.watchingTransfer     = false;
        observationTimer.interval = root.transferDwell;
        observationTimer.start();
    }

    function              completeTransfer() {
        observationTimer.stop();
        stallTimer.stop();
        if (currentState !== KdeConnectTransferController.State.Transferring)
            return;
        currentState = KdeConnectTransferController.State.Completed;
    }

    function              dismiss() {
        observationTimer.stop();
        stallTimer.stop();
        root.handoffPending = false;
        droppedFiles        = [];
        selectedDevice      = null;
        cursor              = 0;
        sentCount           = 0;
        failedCount         = 0;
        stopped             = false;
        failure             = KdeConnectTransferController.Failure.None;
        watchingTransfer    = false;
        sawTransfer         = false;
        maxPercent          = 0;
        currentState        = KdeConnectTransferController.State.Idle;
    }

    function              goBack() {
        if (currentState === KdeConnectTransferController.State.SelectingDevice || currentState === KdeConnectTransferController.State.ConfirmDevice)
            currentState = KdeConnectTransferController.State.FilesDropped;
    }

    function              goToConfirmation() {
        currentState = KdeConnectTransferController.State.ConfirmDevice;
    }

    function              goToDeviceSelection() {
        currentState = KdeConnectTransferController.State.SelectingDevice;
    }

    // One handoff in flight at a time, so every reply belongs to the file that
    // started it and Stop sending still has something to cancel.

    function              pumpNext() {
        root.handoffPending = false;

        if (root.stopped || root.cursor >= root.totalCount) {
            root.beginObservation();
            return;
        }

        const path = String(root.droppedFiles[root.cursor]);
        root.cursor++;

        if (!KdeConnectShare.fileExists(path)) {
            root.recordFailure(KdeConnectTransferController.Failure.Missing);
            root.pumpNext();
            return;
        }
        if (!KdeConnectShare.isReadableFile(path)) {
            root.recordFailure(KdeConnectTransferController.Failure.Unreadable);
            root.pumpNext();
            return;
        }

        root.handoffPending = true;
        KdeConnectShare.share(root.selectedDevice.id, path);
    }

    function              recordFailure(kind) {
        root.failedCount++;
        if (root.failure === KdeConnectTransferController.Failure.None)
            root.failure = kind;
    }

    function              startTransfer() {
        if (currentState !== KdeConnectTransferController.State.ConfirmDevice)
            return;
        if (!selectedDevice || totalCount === 0)
            return;
        currentState = KdeConnectTransferController.State.Transferring;
        root.cursor  = 0;
        root.pumpNext();
    }

    function              stopSending() {
        if (currentState !== KdeConnectTransferController.State.Transferring)
            return;
        root.stopped = true;
        root.cursor  = root.totalCount;
        if (!root.handoffPending)
            root.beginObservation();
    }

    Connections {

        function onShared(deviceId) {
            root.sentCount++;
            root.pumpNext();
        }

        function onShareFailed(deviceId, errorMessage) {
            root.recordFailure(KdeConnectTransferController.Failure.Unreachable);
            root.pumpNext();
        }

        target: KdeConnectShare
    }

    Connections {

        function onActiveChanged() {
            if (KdeConnectTransferTracker.active && !KdeConnectTransferTracker.receiving) {
                if (!root.watchingTransfer) {
                    // Real progress: the dwell fallback must not cut it short.
                    observationTimer.stop();
                    root.watchingTransfer = true;
                }
                root.sawTransfer = true;
                root.maxPercent  = Math.max(root.maxPercent, KdeConnectTransferTracker.percent);
                stallTimer.restart();
                return;
            }
            // It can close while files are still queued, so wait for the queue too.
            if (root.sawTransfer && !root.handoffPending)
                root.completeTransfer();
        }

        function onPercentChanged() {
            if (KdeConnectTransferTracker.receiving)
                return;
            const advanced  = KdeConnectTransferTracker.percent > root.maxPercent;
            root.maxPercent = Math.max(root.maxPercent, KdeConnectTransferTracker.percent);
            if (root.watchingTransfer && advanced)
                stallTimer.restart();
        }

        target: KdeConnectTransferTracker
    }

    Timer {
        id: observationTimer

        repeat: false
        onTriggered: root.completeTransfer()
    }

    Timer {
        id: stallTimer

        interval: root.stallMs
        repeat: false
        onTriggered: root.completeTransfer()
    }
}
