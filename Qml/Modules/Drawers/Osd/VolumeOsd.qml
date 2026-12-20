pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.States
import qs.Services.Audio

Item {
    id: root

    required property bool opened

    readonly property int  baseWidth: 60
    readonly property real preferredWidth: {
        const content = loader.item as VolumeOsdContent;
        return baseWidth + (VolumeService.openPerAppVolume && content ? content.perAppWidth + VolumeService.itemSpacing : 0);
    }

    clip: true

    Loader {
        id: loader

        active: root.visible
        anchors.fill: parent
        asynchronous: true
        enabled: root.opened
        sourceComponent: VolumeOsdContent {
            controller: VolumeService
            linkTracker: VolumeService.linkTracker
        }
        onActiveChanged: {
            if (!active && !GlobalStates.isOSDVisible("volume"))
                VolumeService.openPerAppVolume = false;
        }
    }
}
