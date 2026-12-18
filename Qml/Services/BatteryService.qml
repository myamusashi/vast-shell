pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Vast.SystemUsage

import qs.Core.Configs
import qs.Services.Notifications

Singleton {
    id: root

    readonly property var  batteries: SystemUsageMonitor.batteries
    readonly property bool charging: UPower.displayDevice.state == UPowerDeviceState.Charging
    readonly property int  criticalLevel: Configs.generals.battery.criticalLevel
    readonly property bool discharging: UPower.displayDevice.state === UPowerDeviceState.Discharging
    readonly property int  foundBattery: SystemUsageMonitor.batteryCount
    readonly property real overallBatteryHealth: SystemUsageMonitor.overallBatteryHealth
    readonly property int  percentage: UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 100
    readonly property real totalCurrentCapacity: SystemUsageMonitor.totalCurrentCapacity
    readonly property real totalDesignCapacity: SystemUsageMonitor.totalDesignCapacity

    property bool          criticalNotified: false

    function               checkCriticalLevel(): void {
        if (!UPower.displayDevice.ready || !UPower.displayDevice.isLaptopBattery)
            return;

        if (!root.discharging || root.percentage > root.criticalLevel) {
            root.criticalNotified = false;
            return;
        }

        if (root.criticalNotified)
            return;

        root.criticalNotified = true;
        DesktopNotifyService.sendNotification(qsTr("Critical battery level"), qsTr("Battery is at %1%. Plug in a charger immediately!").arg(root.percentage), "critical", "battery-caution", "vast-shell", []);
    }

    function               formatCapacity(microWh) {
        return (microWh / 1000000).toFixed(2) + " Wh";
    }

    Component.onCompleted: checkCriticalLevel()
    onCriticalLevelChanged: checkCriticalLevel()
    onDischargingChanged: checkCriticalLevel()
    onPercentageChanged: checkCriticalLevel()

    Connections {

        function onReadyChanged() {
            root.checkCriticalLevel();
        }

        target: UPower.displayDevice
    }
}
