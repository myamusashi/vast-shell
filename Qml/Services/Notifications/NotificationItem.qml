pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import Vast.ImageCache
import Vast.Notifications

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
            NotificationsService.syncNotification(notif);
        }

        function onAppNameChanged() {
            notif.appName = notif.notification.appName;
            notif.classifyAndSync(true);
        }

        function onBodyChanged() {
            notif.body = notif.notification.body;
            notif.classifyAndSync(true);
        }

        function onClosed() {
            notif.close();
        }

        function onDesktopEntryChanged() {
            notif.desktopEntry = notif.notification.desktopEntry;
            notif.classifyAndSync(true);
        }

        function onExpireTimeoutChanged() {
            notif.expireTimeout = notif.notification.expireTimeout;
        }

        function onHasActionIconsChanged() {
            notif.hasActionIcons = notif.notification.hasActionIcons;
        }

        function onHasInlineReplyChanged() {
            notif.hasInlineReply = notif.notification.hasInlineReply;
            notif.classifyAndSync(true);
        }

        function onHintsChanged() {
            notif.hints = notif.notification.hints ?? ({});
            notif.classifyAndSync(true);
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
            notif.classifyAndSync(true);
        }

        function onTransientChanged() {
            notif.isTransient = notif.notification.transient;
        }

        function onUrgencyChanged() {
            notif.urgency = notif.notification.urgency;
            NotificationsService.syncNotification(notif);
        }

        target: notif.notification
    }
    readonly property string      timeStr: FormatTimeUtils.formatCompactAge(Time.date.getTime() - time.getTime())

    property list<var>            actions: []
    property string               appDisplayName: ""
    property string               appIcon: ""
    property string               appKey: ""
    property string               appName: ""
    property string               body: ""
    property string               category: ""
    property bool                 closed: false
    property string               desktopEntry: ""
    property string               displayBody: ""
    property real                 expireTimeout: 5000
    property string               groupKey: ""
    property string               groupTitle: ""
    property bool                 hasActionIcons: false
    property bool                 hasInlineReply: false
    property var                  hints: ({})
    property string               idNotif: ""
    property string               image: ""
    property string               inlineReplyPlaceholder: ""
    property bool                 isConversation: false
    property bool                 isTransient: false
    property var                  locks: new Set()
    property Notification         notification
    property bool                 popup: false
    property bool                 resident: false
    property string               senderName: ""
    property string               summary: ""
    property date                 time: new Date()
    property string               uid: ""
    property int                  urgency: NotificationUrgency.Normal

    function                      classifyAndSync(shouldSync: bool): void {
        const info     = NotificationClassifier.classify(appName, desktopEntry, summary, body, hints ?? ({}), hasInlineReply);
        appKey         = info.appKey;
        appDisplayName = info.appDisplayName;
        groupKey       = info.groupKey;
        groupTitle     = info.groupTitle;
        senderName     = info.senderName;
        displayBody    = info.displayBody;
        isConversation = info.isConversation;
        category       = info.category;

        if (shouldSync)
            NotificationsService.syncNotification(notif);
    }

    function                      close() {
        closed = true;
        popup  = false;
        NotificationsService.removeFromStacks(this);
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
        popup  = false;
        NotificationsService.removeFromStacks(this);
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

    onPopupChanged: {
        if (uid !== "")
            NotificationsService.syncPopupState(notif);
    }
    Component.onCompleted: {
        if (!notification) {
            if (groupKey === "")
                classifyAndSync(false);
            else if (displayBody === "" && body !== "")
                displayBody = body;
            return;
        }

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
        desktopEntry           = notification.desktopEntry;
        image                  = cachedImage;
        expireTimeout          = notification.expireTimeout;
        urgency                = notification.urgency;
        resident               = notification.resident;
        isTransient            = notification.transient;
        hasActionIcons         = notification.hasActionIcons;
        hasInlineReply         = notification.hasInlineReply;
        inlineReplyPlaceholder = notification.inlineReplyPlaceholder;
        hints                  = notification.hints ?? ({});
        actions                = mapActions(notification.actions);

        classifyAndSync(false);
    }
    Component.onDestruction: {
        if (connection.target)
            connection.target = null;
    }
}
