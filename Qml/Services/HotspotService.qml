pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

import qs.Services
import qs.Services.Notifications

Singleton {
    id: root

    property string          band: ""
    property int             channel: 6
    property string          errorMessage: ""

    enum Status {
        Inactive    = 0,
        Starting    = 1,
        Active      = 2,
        Stopping    = 3,
        ErrorStatus = 4
    }

    // prefer a active device as hotspot interface
    readonly property string hotspotInterface: wifiDevicePicker.hotspotInterface
    readonly property bool   isActive: status === HotspotService.Status.Active

    property string          password: ""
    property bool            pendingRestart: false
    property string          ssid: ""
    property int             status: HotspotService.Status.Inactive

    // Prefer a connected ethernet device as upstream
    readonly property string upstreamInterface: SystemUsageService.wiredInterface

    function                 restart() {
        if (status === HotspotService.Status.Starting || status === HotspotService.Status.Stopping)
            return;
        if (isActive) {
            pendingRestart = true;
            stop();
        } else {
            start();
        }
    }

    function                 setError(msg) {
        errorMessage = msg;
        status       = HotspotService.Status.ErrorStatus;
        console.warn("[Hotspot] Error:", msg);
        ToastService.show(qsTr("[Hotspot] Error: %1").arg(msg), qsTr("Hotspot"), "network-wireless-hotspot-symbolic", 3000);
    }

    function                 start() {
        if (status === HotspotService.Status.Active || status === HotspotService.Status.Starting)
            return;
        if (!hotspotInterface) {
            setError("No wireless interface available");
            return;
        }

        // Apply defaults at start time, not at bind time
        const effectiveSsid           = root.ssid || "Quickshell";
        const effectivePassword       = root.password || "password123";
        const effectiveBand           = root.band || "bg";
        const effectiveChannel        = root.channel || 6;

        status                        = HotspotService.Status.Starting;
        errorMessage                  = "";
        createHotspot.command         = ["nmcli", "con", "add", "type", "wifi", "ifname", hotspotInterface, "con-name", "Hotspot", "autoconnect", "no", "ssid", effectiveSsid, "mode", "ap", "ipv4.method", "shared", "wifi-sec.key-mgmt", "wpa-psk", "wifi-sec.psk", effectivePassword, "wifi.band", effectiveBand, "wifi.channel", String(effectiveChannel)];
        deleteExistingHotspot.running = true;
    }

    function                 stop() {
        if (status !== HotspotService.Status.Active)
            return;
        status              = HotspotService.Status.Stopping;
        stopHotspot.running = true;
    }

    function                 toggle() {
        isActive ? stop() : start();
    }

    Component.onCompleted: {
        queryStatus.running = true;
    }

    Instantiator {
        id: wifiDevicePicker

        readonly property string hotspotInterface: {
            for (let i = 0; i < count; i++) {
                const item = objectAt(i);
                // qmllint disable
                if (item && item.isWifi && item.ifname)
                    return item.ifname;
                // qmllint enable
            }
            return "";
        }

        model: Networking.devices
        delegate: QtObject {
            // qmllint enable
            readonly property string        ifname: isWifi ? (modelData.name ?? "") : ""

            // qmllint disable
            required property NetworkDevice modelData

            readonly property bool          isWifi: modelData.type === DeviceType.Wifi
        }
    }

    Process {
        id: deleteExistingHotspot

        command: ["nmcli", "con", "delete", "Hotspot"]
        stderr: StdioCollector {}
        // qmllint disable
        onExited: {
            // qmllint enable
            createHotspot.running = true;
        }
    }

    Process {
        id: createHotspot

        command: []
        stderr: StdioCollector {
            id: stdCreateHotspot
        }

        // qmllint disable
        onExited: code => {
            // qmllint enable
            if (code !== 0) {
                root.setError("Failed to create hotspot connection: " + stdCreateHotspot.text);
                return;
            }
            startHotspot.running = true;
        }
    }

    Process {
        id: startHotspot

        command: ["nmcli", "con", "up", "Hotspot"]
        stderr: StdioCollector {
            id: stdStartHotspot
        }

        // qmllint disable
        onExited: code => {
            // qmllint enable
            if (code !== 0) {
                root.setError("Failed to bring up hotspot: " + stdStartHotspot.text);
                return;
            }
            root.status      = HotspotService.Status.Active;
            const activeSsid = root.ssid || "Quickshell";
            console.info("[Hotspot] Active on", root.hotspotInterface, "| SSID:", activeSsid);
            ToastService.show(qsTr("[Hotspot] Active on %1 | SSID: %2").arg(root.hotspotInterface).arg(activeSsid), qsTr("Hotspot"), "network-wireless-hotspot-symbolic", 3000);
        }
    }

    Process {
        id: stopHotspot

        command: ["bash", "-c", "nmcli con down Hotspot; nmcli con delete Hotspot"]
        stderr: StdioCollector {
            id: stdStopHotspot
        }

        // qmllint disable
        onExited: code => {
            // qmllint enable
            if (code !== 0) {
                console.warn("[Hotspot] Stop exited with code", code, stdStopHotspot.text);
                ToastService.show(qsTr("[Hotspot] Stop exited with code %1: %2").arg(code).arg(stdStopHotspot.text), qsTr("Hotspot"), "network-wireless-hotspot-symbolic", 3000);
            }
            root.status = HotspotService.Status.Inactive;
            console.info("[Hotspot] Hotspot stopped");
            if (root.pendingRestart) {
                root.pendingRestart = false;
                root.start();
                return;
            }
            ToastService.show(qsTr("Hotspot stopped"), qsTr("Hotspot"), "network-wireless-hotspot-symbolic", 3000);
        }
    }

    Process {
        id: queryStatus

        command: ["nmcli", "-t", "-f", "NAME,STATE", "con", "show", "--active"]
        stderr: StdioCollector {}
        stdout: StdioCollector {
            id: stdQueryStatus

            onStreamFinished: {
                const data = text.trim();
                if (data.split("\n").some(line => line.startsWith("Hotspot:")))
                    root.status = HotspotService.Status.Active;
            }
        }

        // qmllint disable
        onExited: code => {
            // qmllint enable
            if (code !== 0) {
                console.warn("[Hotspot] Status query failed (", code, "):", stdQueryStatus.text);
                root.status = HotspotService.Status.Inactive;
            }
        }
    }
}
