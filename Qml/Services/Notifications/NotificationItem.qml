pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Vast.ImageCache

import qs.Core.Utils
import qs.Services.Notifications

QtObject {
    id: notif

    readonly property Connections connection: Connections {

        function onActionsChanged() {
            notif.actions = notif.mapActions(notif.notification.actions);
        }

        function onAppIconChanged() {
            notif.appIcon = notif.notification.appIcon;
        }

        function onAppNameChanged() {
            notif.appName = notif.notification.appName;
        }

        function onBodyChanged() {
            notif.body = notif.notification.body;
        }

        function onClosed() {
            notif.close();
        }

        function onExpireTimeoutChanged() {
            notif.expireTimeout = notif.notification.expireTimeout;
        }

        function onHasActionIconsChanged() {
            notif.hasActionIcons = notif.notification.hasActionIcons;
        }

        function onHasInlineReplyChanged() {
            notif.hasInlineReply = notif.notification.hasInlineReply;
        }

        function onImageChanged() {
            const raw = notif.notification.image ?? "";

            if (!raw || raw === "") {
                notif.image = "";
                return;
            }

            if (raw.startsWith("image://")) {
                if (raw.startsWith("image://icon//")) {
                    notif.image = "file:///" + raw.slice("image://icon//".length);
                } else if (raw.startsWith("image://icon/")) {
                    notif.image = raw;
                } else if (notif.notification && notif.notification.id) {
                    notif.image = ImageCache.saveProviderImageQml(raw, "notif-" + notif.notification.id);
                }
            } else {
                notif.image = raw;
            }
        }

        function onInlineReplyPlaceholderChanged() {
            notif.inlineReplyPlaceholder = notif.notification.inlineReplyPlaceholder;
        }

        function onResidentChanged() {
            notif.resident = notif.notification.resident;
        }

        function onSummaryChanged() {
            notif.summary = notif.notification.summary;
        }

        function onUrgencyChanged() {
            notif.urgency = notif.notification.urgency;
        }

        target: notif.notification
    }
    readonly property string      timeStr: FormatTimeUtils.formatCompactAge(Time.date.getTime() - time.getTime())

    property list<var>            actions: []
    property string               appIcon: ""
    property string               appName: ""
    property string               body: ""
    property bool                 closed: false
    property string               desktopEntry: ""
    property real                 expireTimeout: 5000
    property bool                 hasActionIcons: false
    property bool                 hasInlineReply: false
    property string               idNotif: ""
    property string               image: ""
    property string               inlineReplyPlaceholder: ""
    property var                  locks: new Set()
    property Notification         notification
    property bool                 popup: false
    property bool                 resident: false
    property string               summary: ""
    property date                 time: new Date()
    property int                  urgency: NotificationUrgency.Normal

    function                      close() {
        closed = true;
        if (locks.size === 0 && NotificationsService.notifications.includes(this)) {
            NotificationsService.notifications = NotificationsService.notifications.filter(item => item !== this);
            ImageCache.evictKey("notif-" + idNotif);
            if (notification)
                notification.dismiss();
            connection.target = null;
            destroy();
        }
    }

    function                      closeQuiet() {
        closed = true;
        if (locks.size === 0 && NotificationsService.notifications.includes(this)) {
            NotificationsService.notifications = NotificationsService.notifications.filter(item => item !== this);
            if (notification)
                notification.dismiss();
            connection.target = null;
            destroy();
        }
    }

    function                      dismissPopup() {
        popup = false;
    }

    function                      lock(item) {
        locks.add(item);
    }

    function                      mapActions(rawActions) {
        const mapped = [];
        const list   = rawActions ?? [];
        for (let i = 0; i < list.length; i++) {
            const action = list[i];
            mapped.push({
                identifier: action.identifier,
                text: action.text,
                invoke: () => action.invoke()
            });
        }
        return mapped;
    }

    function                      sendInlineReply(text) {
        const trimmed = text.trim();

        if (!notification || closed || !hasInlineReply || trimmed === "")
            return;

        notification.sendInlineReply(trimmed);
    }

    function                      unlock(item) {
        locks.delete(item);
        if (closed)
            close();
    }

    Component.onCompleted: {
        if (!notification)
            return;

        const raw       = notification.image ?? "";
        let cachedImage = raw;
        if (raw.startsWith("image://")) {
            if (raw.startsWith("image://icon//"))
                cachedImage = "file:///" + raw.slice("image://icon//".length);
            else if (raw.startsWith("image://icon/"))
                cachedImage = raw;
            else
                cachedImage = ImageCache.saveProviderImageQml(raw, "notif-" + notification.id);
        }

        idNotif                = notification.id;
        summary                = notification.summary;
        body                   = notification.body;
        appIcon                = notification.appIcon;
        appName                = notification.appName;
        image                  = cachedImage;
        expireTimeout          = notification.expireTimeout;
        urgency                = notification.urgency;
        resident               = notification.resident;
        hasActionIcons         = notification.hasActionIcons;
        hasInlineReply         = notification.hasInlineReply;
        inlineReplyPlaceholder = notification.inlineReplyPlaceholder;
        actions                = mapActions(notification.actions);
    }
    Component.onDestruction: {
        if (connection.target)
            connection.target = null;
    }
}
