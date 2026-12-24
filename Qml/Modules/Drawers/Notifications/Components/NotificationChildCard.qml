pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property var  notif

    readonly property bool critical: (root.notif?.urgency ?? NotificationUrgency.Normal) === NotificationUrgency.Critical
    readonly property bool replyFocused: contentLayout.replyFocused

    property bool          isConversation: false

    signal                 dismissRequested

    clip: true
    implicitHeight: cardRect.implicitHeight
    implicitWidth: parent ? parent.width : 0

    NAnim {
        id: swipeOutAnim

        duration: Appearance.animations.durations.small
        property: "x"
        target: cardRect
        onFinished: fadeOutAnim.start()
    }

    NAnim {
        id: fadeOutAnim

        duration: Appearance.animations.durations.small
        from: 1.0
        property: "opacity"
        target: cardRect
        to: 0.0
        onFinished: root.dismissRequested()
    }

    SpringAnimation {
        id: springBackAnim

        damping: 0.35
        property: "x"
        spring: 2.5
        target: cardRect
        to: 0
    }

    StyledRect {
        id: cardRect

        color: root.critical ? Qt.alpha(ColorsService.m3Colors.m3ErrorContainer, 0.85) : ColorsService.m3Colors.m3SurfaceContainerHigh
        implicitHeight: childRow.implicitHeight + Appearance.padding.smaller * 2
        radius: Appearance.rounding.small
        width: root.width

        border {
            color: root.critical ? ColorsService.m3Colors.m3Error : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.25)
            width: 1
        }

        RippleMouseArea {
            id: childDragArea

            anchors.fill: parent
            hoverEnabled: true

            drag {
                axis: Drag.XAxis
                maximumX: root.width
                minimumX: -root.width
                target: cardRect
                onActiveChanged: {
                    if (drag.active)
                        return;
                    if (Math.abs(cardRect.x) > root.width * 0.35) {
                        swipeOutAnim.to = cardRect.x > 0 ? root.width * 1.1 : -root.width * 1.1;
                        swipeOutAnim.start();
                    } else {
                        springBackAnim.start();
                    }
                }
            }
        }

        Row {
            id: childRow

            spacing: Appearance.spacing.smaller

            anchors {
                left: parent.left
                leftMargin: Appearance.padding.smaller
                right: parent.right
                rightMargin: Appearance.padding.smaller
                top: parent.top
                topMargin: Appearance.padding.smaller
            }

            NotificationIcon {
                id: iconLayout

                modelData: root.notif
            }

            NotificationContent {
                id: contentLayout

                compactHeader: true
                modelData: root.notif
                showDismissButton: true
                width: parent.width - iconLayout.width - parent.spacing
                onDismissRequested: root.dismissRequested()
            }
        }
    }
}
