pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Modules.Drawers.Notifications.Components
import qs.Services.Notifications

ListView {
    id: root

    property bool centered: false

    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: Math.max(0, height)
    clip: true
    model: NotificationsService.popupStackModel
    spacing: Appearance.spacing.small
    delegate: NotificationWrapper {
        required property int index

        centered: root.centered
    }
    displaced: Transition {

        NAnim {
            duration: Appearance.animations.durations.small
            easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
            properties: "y"
        }
    }
    move: Transition {

        NAnim {
            duration: Appearance.animations.durations.small
            easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
            properties: "y"
        }
    }
}
