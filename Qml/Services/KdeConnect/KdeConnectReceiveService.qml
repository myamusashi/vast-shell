pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Vast.KdeConnect as VUTILS

import qs.Services
import qs.Services.KdeConnect

Singleton {
    id: root

    readonly property int    dismissMs: 3000
    readonly property bool   isReceived: currentState === KdeConnectReceiveService.State.Received
    readonly property bool   isReceiving: currentState === KdeConnectReceiveService.State.Receiving
    readonly property string label: KdeConnectTransferTracker.label
    readonly property int    outcome: (gotFile || maxPercent >= 100) ? KdeConnectReceiveService.Outcome.Received : KdeConnectReceiveService.Outcome.Interrupted
    readonly property int    percent: maxPercent
    readonly property string sizeText: KdeConnectTransferTracker.sizeText

    property int             currentState: KdeConnectReceiveService.State.Idle
    property string          deviceId: ""
    property string          deviceName: ""
    property string          fileName: ""
    property bool            gotFile: false // the daemon's completion signal arrived; see recordFile
    property Component       islandContent: null
    property int             islandRequestId: -1
    property int             maxPercent: 0 // sticky, so a dropped percentage never rewinds the island

    function                 baseName(url) {
        const raw = String(url).split("/").pop();
        try {
            return decodeURIComponent(raw);
        } catch (error) {
            return raw;
        }
    }

    function                 beginReceiving() {
        if (root.currentState !== KdeConnectReceiveService.State.Idle)
            return;
        dismissTimer.stop();
        root.deviceId     = "";
        root.deviceName   = "";
        root.fileName     = "";
        root.gotFile      = false;
        root.maxPercent   = Math.max(0, KdeConnectTransferTracker.percent);
        root.currentState = KdeConnectReceiveService.State.Receiving;
        root.openIsland();
    }

    function                 dismiss() {
        dismissTimer.stop();
        if (root.islandRequestId >= 0)
            DynamicIslandService.dismiss(root.islandRequestId);
        root.islandRequestId = -1;
        root.deviceId        = "";
        root.gotFile         = false;
        root.deviceName      = "";
        root.fileName        = "";
        root.maxPercent      = 0;
        root.currentState    = KdeConnectReceiveService.State.Idle;
    }

    enum State {
        Idle,
        Receiving,
        Received
    }
    enum Outcome {
        Received,
        Interrupted
    }
    // The window is the only end-of-transfer signal that always arrives; the
    // file name may show up before it or not at all.

    function                 finishReceiving() {
        if (root.currentState !== KdeConnectReceiveService.State.Receiving)
            return;
        root.currentState = KdeConnectReceiveService.State.Received;
        root.showResult();
        dismissTimer.restart();
    }

    function                 openIsland() {
        if (root.islandContent === null)
            return;
        // A finite result left over from an earlier transfer gives way to this one.
        if (root.islandRequestId >= 0)
            DynamicIslandService.dismiss(root.islandRequestId);
        root.islandRequestId = DynamicIslandService.show(root.islandContent, 0);
    }

    function                 recordFile(receivedDeviceId, destinationUrl) {
        root.deviceId     = receivedDeviceId;
        root.deviceName   = KdeConnectService.deviceById(receivedDeviceId)?.name ?? "";
        root.fileName     = root.baseName(destinationUrl);
        root.gotFile      = true;
        root.currentState = KdeConnectReceiveService.State.Received;
        root.showResult();
        dismissTimer.restart();
    }

    function                 showResult() {
        if (root.islandContent === null) {
            root.islandRequestId = -1;
            return;
        }
        if (root.islandRequestId >= 0)
            DynamicIslandService.dismiss(root.islandRequestId);
        root.islandRequestId = DynamicIslandService.show(root.islandContent, root.dismissMs);
    }

    Component.onCompleted: {
        if (KdeConnectTransferTracker.receiving)
            root.beginReceiving();
        VUTILS.KdeConnectReceive.watchDevices(KdeConnectService.allDevices.map(device => device.id));
    }

    Connections {

        function onAllDevicesChanged() {
            VUTILS.KdeConnectReceive.watchDevices(KdeConnectService.allDevices.map(device => device.id));
        }

        target: KdeConnectService
    }

    Connections {

        function onFileReceived(deviceId, destinationUrl) {
            root.recordFile(deviceId, destinationUrl);
        }

        target: VUTILS.KdeConnectReceive
    }

    Connections {

        function onPercentChanged() {
            if (root.isReceiving)
                root.maxPercent = Math.max(root.maxPercent, KdeConnectTransferTracker.percent);
        }

        function onReceivingChanged() {
            if (KdeConnectTransferTracker.receiving)
                root.beginReceiving();
            else
                root.finishReceiving();
        }

        target: KdeConnectTransferTracker
    }

    Timer {
        id: dismissTimer

        interval: root.dismissMs
        repeat: false
        onTriggered: root.dismiss()
    }
}
