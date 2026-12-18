pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Services

import "Components"

ListView {
    id: root

    property bool centered: false

    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: Math.max(0, height)
    clip: true
    spacing: Appearance.spacing.small
    delegate: Wrapper {
        required property int index
        required property var modelData

        centered: root.centered
        isPopup: true
        notif: modelData
    }
    model: ScriptModel {
        values: [...Notifs.popups]
    }
}
