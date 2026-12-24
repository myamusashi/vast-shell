pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Notifications

Item {
    id: root

    required property string appIcon
    required property string appName
    required property bool   expanded
    required property string groupKey
    required property string groupTitle
    required property bool   isConversation
    required property var    items
    required property var    latestNotification
    required property real   latestTimestamp
    required property int    revision
    required property int    stackCount
    required property int    urgency

    readonly property bool   isTimerPaused: notifHover.hovered || stackCard.pressed || stackCard.dragging || root.expanded || stackCard.anyReplyFocused

    property bool            centered: false
    property real            timerDuration: resolveTimeout()
    property real            timerProgress: 1.0
    property real            timerRemaining: timerDuration
    property real            timerStartTime: 0

    function                 pauseTimer(): void {
        if (dismissTimer.running) {
            timerRemaining = Math.max(0, timerRemaining - (Date.now() - timerStartTime));
            dismissTimer.stop();
        }
        if (progressAnim.running && !progressAnim.paused)
            progressAnim.pause();
    }

    function                 resetTimer(): void {
        timerDuration  = resolveTimeout();
        timerRemaining = timerDuration;
        timerProgress  = 1.0;
        progressAnim.stop();
        dismissTimer.stop();

        if (!root.isTimerPaused) {
            timerStartTime        = Date.now();
            dismissTimer.interval = timerDuration;
            dismissTimer.start();
            progressAnim.from     = 1.0;
            progressAnim.duration = timerDuration;
            progressAnim.start();
        }
    }

    function                 resolveTimeout(): real {
        const baseTimeout = Math.max(2000, Configs.notification.popupTimeout);
        const appExpire   = root.latestNotification?.expireTimeout ?? -1;
        let effective     = appExpire > 0 ? Math.max(2000, Math.min(30000, appExpire)) : baseTimeout;
        if (root.urgency === NotificationUrgency.Critical)
            effective = Math.max(effective * 2, 10000);
        return effective;
    }

    function                 resumeTimer(): void {
        if (root.isTimerPaused || timerRemaining <= 0)
            return;

        if (!dismissTimer.running) {
            dismissTimer.interval = timerRemaining;
            timerStartTime        = Date.now();
            dismissTimer.start();
        }
        if (progressAnim.paused) {
            progressAnim.resume();
        } else if (!progressAnim.running) {
            progressAnim.from     = timerProgress;
            progressAnim.duration = timerRemaining;
            progressAnim.start();
        }
    }

    clip: false
    implicitHeight: stackCard.implicitHeight
    implicitWidth: parent ? parent.width : 0
    x: parent ? parent.width : 0
    onIsTimerPausedChanged: {
        if (isTimerPaused)
            pauseTimer();
        else
            resumeTimer();
    }
    onRevisionChanged: {
        if (revision > 1)
            resetTimer();
    }
    Component.onCompleted: slideInAnim.start()
    Component.onDestruction: {
        dismissTimer.stop();
        progressAnim.stop();
        slideInAnim.stop();
        slideOutAnim.stop();
    }
    ListView.onPooled: {
        dismissTimer.stop();
        progressAnim.stop();
        slideInAnim.stop();
        slideOutAnim.stop();
    }
    ListView.onReused: {
        x = parent ? parent.width : 0;
        slideInAnim.start();
    }

    Timer {
        id: dismissTimer

        interval: root.timerDuration
        onTriggered: slideOutAnim.start()
    }

    NAnim {
        id: progressAnim

        duration: root.timerDuration
        easing.type: Easing.Linear
        from: 1.0
        property: "timerProgress"
        target: root
        to: 0.0
    }

    NAnim {
        id: slideInAnim

        duration: Appearance.animations.durations.emphasized
        easing.bezierCurve: Appearance.animations.curves.emphasized
        from: root.parent ? root.parent.width : 0
        property: "x"
        target: root
        to: 0
        onFinished: root.resetTimer()
    }

    NAnim {
        id: slideOutAnim

        duration: Appearance.animations.durations.emphasizedAccel
        easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
        property: "x"
        target: root
        to: root.parent ? root.parent.width : 0
        onFinished: NotificationsService.dismissPopupGroup(root.groupKey)
    }

    Item {
        id: cardContainer

        implicitHeight: stackCard.implicitHeight

        anchors {
            left: parent.left
            leftMargin: root.centered ? 0 : 10
            right: parent.right
            top: parent.top
        }

        HoverHandler {
            id: notifHover
        }

        NotificationStackCard {
            id: stackCard

            appIcon: root.appIcon
            appName: root.appName
            expanded: root.expanded
            groupKey: root.groupKey
            groupTitle: root.groupTitle
            isConversation: root.isConversation
            items: root.items
            latestNotification: root.latestNotification
            latestTimestamp: root.latestTimestamp
            showTimer: true
            stackCount: root.stackCount
            swipeEnabled: true
            timerPaused: root.isTimerPaused
            timerProgress: root.timerProgress
            urgency: root.urgency
            width: parent.width
            onDismissGroupRequested: {
                dismissTimer.stop();
                progressAnim.stop();
                NotificationsService.closeGroup(root.groupKey);
            }
            onDismissItemRequested: item => {
                if (item)
                    item.close();
            }
            onSwipedOut: {
                dismissTimer.stop();
                progressAnim.stop();
                NotificationsService.closeGroup(root.groupKey);
            }
            onToggleExpandRequested: NotificationsService.popupStackModel.toggleExpanded(root.groupKey)
        }
    }
}
