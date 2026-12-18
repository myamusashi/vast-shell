pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Modules.DynamicIslandHost
import qs.Services.KdeConnect

Scope {

    Component {
        id: islandContent

        KDEConnectIslandContent {}
    }

    IslandHost {
        content: islandContent
        propertyName: "islandContent"
        service: KdeConnectReceiveService
    }
}
