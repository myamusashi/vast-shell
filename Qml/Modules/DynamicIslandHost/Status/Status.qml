pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Modules.DynamicIslandHost
import qs.Services.Notifications

Scope {
    id: root

    Component {
        id: islandContent

        StatusIslandContent {}
    }

    BatteryStatus {}

    BluetoothStatus {}

    NetworkStatus {}

    IslandHost {
        content: islandContent
        propertyName: "islandContent"
        service: StatusNotificationsService
    }

    // Observers run before IslandHost binds the content, so anything they
    // queued at startup is promoted once the binding is live.
    Component.onCompleted: StatusNotificationsService.promoteIfIdle()
}
