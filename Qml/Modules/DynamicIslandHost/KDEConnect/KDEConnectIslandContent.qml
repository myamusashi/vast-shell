pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Services.KdeConnect

Item {
    id: root

    property real islandRadius: Appearance.rounding.full

    anchors.fill: parent
    implicitHeight: {
        var child = stackLayout.children[stackLayout.currentIndex];
        return Math.max(44, (child ? child.implicitHeight : 0) + 16);
    }
    implicitWidth: {
        var child = stackLayout.children[stackLayout.currentIndex];
        return Math.max(120, (child ? child.implicitWidth : 0) + 24);
    }

    StackLayout {
        id: stackLayout

        anchors.fill: parent
        currentIndex: KdeConnectReceiveService.isReceiving ? 0 : 1

        ReceivingContent {
            active: KdeConnectReceiveService.isReceiving
            island: KdeConnectReceiveService
        }

        ReceivedContent {
            active: KdeConnectReceiveService.isReceived
            island: KdeConnectReceiveService
        }
    }
}
