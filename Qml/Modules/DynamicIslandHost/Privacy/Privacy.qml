pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Services
import qs.Modules.DynamicIslandHost

Scope {
    id: root

    readonly property bool isPrivacyNodesEnabled: Configs.privacy.enablePrivacyIndicator && Configs.privacy.enablePrivacyIndicatorOnDynamicIsland

    Component {
        id: cameraContent

        PrivacyIslandContent {
            kind: "camera"
        }
    }

    Component {
        id: screenshareContent

        PrivacyIslandContent {
            kind: "screenshare"
        }
    }

    Component {
        id: audioInContent

        PrivacyIslandContent {
            kind: "audioIn"
        }
    }

    Component {
        id: audioOutContent

        PrivacyIslandContent {
            kind: "audioOut"
        }
    }

    IslandHost {
        content: root.isPrivacyNodesEnabled ? cameraContent : null
        propertyName: root.isPrivacyNodesEnabled ? "cameraContent" : ""
        service: root.isPrivacyNodesEnabled ? PrivacyService : null
    }

    IslandHost {
        content: root.isPrivacyNodesEnabled ? screenshareContent : null
        propertyName: root.isPrivacyNodesEnabled ? "screenshareContent" : ""
        service: root.isPrivacyNodesEnabled ? PrivacyService : null
    }

    IslandHost {
        content: root.isPrivacyNodesEnabled ? audioInContent : null
        propertyName: root.isPrivacyNodesEnabled ? "audioInContent" : ""
        service: root.isPrivacyNodesEnabled ? PrivacyService : null
    }

    IslandHost {
        content: root.isPrivacyNodesEnabled ? audioOutContent : null
        propertyName: root.isPrivacyNodesEnabled ? "audioOutContent" : ""
        service: root.isPrivacyNodesEnabled ? PrivacyService : null
    }
}
