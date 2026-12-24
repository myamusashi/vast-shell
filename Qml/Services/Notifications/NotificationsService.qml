pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Vast.ImageCache
import Vast.Notifications

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Notifications

Singleton {
    id: root

    readonly property NotificationStackModel centerStackModel: centerModel
    readonly property int                    maxNotificationAge: Math.max(86400000, Configs.notification.maximumNotificationAge)
    readonly property int                    maxNotifications: Math.max(1, Configs.notification.maximumNotification)
    readonly property list<NotificationItem> notClosed: notifications.filter(notif => !notif.closed)
    readonly property list<NotificationItem> popups: notifications.filter(notif => notif.popup && !notif.closed)
    readonly property NotificationStackModel popupStackModel: popupModel

    property alias                           dnd: persistentProps.dnd
    property bool                            loaded: false
    property int                             nextUidCounter: 1
    property list<NotificationItem>          notifications: []

    function                                 allocateUid(): string {
        const uid = "notif-" + root.nextUidCounter;
        root.nextUidCounter++;
        return uid;
    }

    function                                 cleanupOldNotifications() {
        const now              = Date.now();
        const oldNotifications = notifications.filter(notif => {
            const age = now - notif.time.getTime();
            return age > maxNotificationAge;
        });

        if (oldNotifications.length > 0) {
            console.log(`Cleaning up ${oldNotifications.length} old notification(s)`);
            ToastService.show(qsTr("Cleaning up %1 old notification(s)").arg(oldNotifications.length), qsTr("Notifications"), "dialog-information", 3000);
            for (const notif of oldNotifications)
                notif.close();
        }
    }

    function                                 clearAll() {
        for (const notif of notifications.slice())
            notif.close();
        popupModel.clear();
        centerModel.clear();
    }

    function                                 closeGroup(groupKey: string): void {
        const items = centerModel.itemsForGroup(groupKey).slice();
        for (const item of items) {
            if (item)
                item.close();
        }
    }

    function                                 dismissPopupGroup(groupKey: string): void {
        const items = popupModel.itemsForGroup(groupKey).slice();
        for (const item of items) {
            if (item)
                item.dismissPopup();
        }
    }

    function                                 enforceNotificationLimit(reserveSlots) {
        cleanupOldNotifications();

        const slots        = reserveSlots === undefined ? 1 : reserveSlots;
        const currentCount = notClosed.length;

        if (currentCount + slots > maxNotifications) {
            const sortedNotifs = notClosed.slice().sort((a, b) => a.time - b.time);
            const toRemove     = currentCount + slots - maxNotifications;

            console.log(`Removing ${toRemove} oldest notification(s) to enforce limit`);
            ToastService.show(qsTr("Removing %1 oldest notification(s) to enforce limit").arg(toRemove), qsTr("Notifications"), "dialog-information", 3000);
            for (let i = 0; i < toRemove && i < sortedNotifs.length; i++)
                sortedNotifs[i].close();
        }
    }

    function                                 forceCleanup() {
        const now = Date.now();
        for (const notif of notifications.slice()) {
            if (now - notif.time.getTime() > maxNotificationAge * 2) {
                notif.locks.clear();
                notif.close();
            }
        }
    }

    function                                 removeFromStacks(notif: NotificationItem): void {
        if (!notif || notif.uid === "")
            return;
        popupModel.removeNotification(notif.uid);
        centerModel.removeNotification(notif.uid);
    }

    function                                 saveNow(): void {
        const persistent = root.notClosed.filter(notif => !notif.isTransient);
        storage.setText(JSON.stringify(persistent.map(notif => {
            let persistentImage = notif.image ?? "";

            if (persistentImage.startsWith("image://") && !persistentImage.startsWith("image://icon/")) {
                const key       = notif.imageCacheKey || ("notif-" + notif.idNotif);
                const cached    = ImageCache.cachedPath(key);
                persistentImage = cached || "";
            }

            return {
                time: notif.time.getTime(),
                id: notif.idNotif,
                imageCacheKey: notif.imageCacheKey,
                summary: notif.summary,
                body: notif.body,
                appIcon: notif.appIcon,
                appName: notif.appName,
                appKey: notif.appKey,
                appDisplayName: notif.appDisplayName,
                groupKey: notif.groupKey,
                groupTitle: notif.groupTitle,
                senderName: notif.senderName,
                displayBody: notif.displayBody,
                isConversation: notif.isConversation,
                category: notif.category,
                image: persistentImage,
                desktopEntry: notif.desktopEntry,
                expireTimeout: notif.expireTimeout,
                urgency: notif.urgency,
                resident: notif.resident,
                hasActionIcons: notif.hasActionIcons,
                actions: notif.actions
            };
        }), null, 2));
    }

    function                                 scheduleSave(): void {
        if (root.loaded)
            saveTimer.restart();
    }

    function                                 syncNotification(notif: NotificationItem): void {
        if (!notif || notif.uid === "")
            return;
        if (notif.closed) {
            removeFromStacks(notif);
            return;
        }

        const ts               = notif.time ? notif.time.getTime() : Date.now();
        const effectiveAppName = notif.appDisplayName !== "" ? notif.appDisplayName : notif.appName;

        centerModel.upsertNotification(notif, notif.uid, notif.groupKey, effectiveAppName, notif.appIcon, notif.groupTitle, notif.isConversation, notif.urgency, ts);
        if (notif.popup)
            popupModel.upsertNotification(notif, notif.uid, notif.groupKey, effectiveAppName, notif.appIcon, notif.groupTitle, notif.isConversation, notif.urgency, ts);
        else
            popupModel.removeNotification(notif.uid);
    }

    function                                 syncPopupState(notif: NotificationItem): void {
        if (!notif || notif.uid === "")
            return;
        if (notif.closed || !notif.popup) {
            popupModel.removeNotification(notif.uid);
            return;
        }
        syncNotification(notif);
    }

    onMaxNotificationAgeChanged: {
        if (loaded)
            cleanupOldNotifications();
    }
    onMaxNotificationsChanged: {
        if (loaded)
            enforceNotificationLimit(0);
    }
    onNotificationsChanged: {
        if (loaded)
            saveTimer.restart();
    }

    NotificationStackModel {
        id: popupModel
    }

    NotificationStackModel {
        id: centerModel
    }

    Timer {
        id: saveTimer

        interval: 2000
        onTriggered: root.saveNow()
    }

    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: root.forceCleanup()
    }

    Timer {
        id: cleanupTimer

        interval: 3600000
        running: true
        repeat: true
        triggeredOnStart: false
        onTriggered: root.cleanupOldNotifications()
    }

    PersistentProperties {
        id: persistentProps

        property bool dnd: false

        reloadableId: "notifs"
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        actionIconsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true
        inlineReplySupported: true
        onNotification: notif => {
            notif.tracked = true;

            root.enforceNotificationLimit(1);

            const comp = notifComponent.createObject(root, {
                uid: root.allocateUid(),
                popup: !persistentProps.dnd,
                notification: notif
            });

            if (comp) {
                root.notifications = [comp, ...root.notifications];
                root.syncNotification(comp);
            }
        }
    }

    FileView {
        id: storage

        path: Paths.cacheDir + "/vast-shell/notifications.json"
        onLoaded: {
            try {
                const content = text();
                if (!content || content.trim() === "") {
                    ToastService.show(qsTr("No cached notifications found"), qsTr("Notifications"));
                    console.log("No cached notifications found");
                    root.loaded = true;
                    return;
                }

                const data = JSON.parse(content);
                if (!Array.isArray(data)) {
                    console.error("Invalid notification cache format");
                    ToastService.show(qsTr("Invalid notification cache format"), qsTr("Notifications"), "dialog-error", 3000);
                    root.loaded = true;
                    return;
                }

                const now       = Date.now();
                let loadedCount = 0;

                for (const notifData of data) {
                    const notifAge = now - notifData.time;
                    if (notifAge > root.maxNotificationAge)
                        continue;

                    // Ephemeral image:// provider URLs (other than theme image://icon/)
                    // cannot survive a reload; resolve local/cached URLs so missing temp
                    // files recover from persistent cache or cleanly fall back to appIcon.
                    const raw     = notifData.image ?? "";
                    let stableUrl = "";
                    if (raw.startsWith("image://icon/"))
                        stableUrl = raw;
                    else if (raw !== "" && !raw.startsWith("image://"))
                        stableUrl = ImageCache.resolvePersistentSource(raw);

                    const notif = notifComponent.createObject(root, {
                        uid: root.allocateUid(),
                        time: new Date(notifData.time),
                        idNotif: notifData.id ?? "",
                        imageCacheKey: notifData.imageCacheKey ?? "",
                        summary: notifData.summary ?? "",
                        body: notifData.body ?? "",
                        appIcon: notifData.appIcon ?? "",
                        appName: notifData.appName ?? "",
                        appKey: notifData.appKey ?? "",
                        appDisplayName: notifData.appDisplayName ?? "",
                        groupKey: notifData.groupKey ?? "",
                        groupTitle: notifData.groupTitle ?? "",
                        senderName: notifData.senderName ?? "",
                        displayBody: notifData.displayBody ?? "",
                        isConversation: Boolean(notifData.isConversation),
                        category: notifData.category ?? "",
                        image: stableUrl,
                        desktopEntry: notifData.desktopEntry ?? "",
                        expireTimeout: notifData.expireTimeout ?? 5000,
                        urgency: notifData.urgency ?? NotificationUrgency.Normal,
                        resident: Boolean(notifData.resident),
                        hasActionIcons: Boolean(notifData.hasActionIcons),
                        actions: notifData.actions ?? []
                    });

                    if (notif) {
                        root.notifications.push(notif);
                        root.syncNotification(notif);
                        loadedCount++;
                    }

                    if (loadedCount >= root.maxNotifications)
                        break;
                }

                root.notifications.sort((a, b) => b.time - a.time);
                console.log(`Loaded ${loadedCount} notification(s) from cache`);
                ToastService.show(qsTr("Loaded %1 notification(s) from cache").arg(loadedCount), qsTr("Notifications"), "dialog-information", 3000);
                root.loaded = true;
            } catch (error) {
                console.error("Failed to load notifications:", error);
                ToastService.show(qsTr("Failed to load notifications: %1").arg(error), qsTr("Notifications"), "dialog-error", 3000);
                root.loaded = true;
            }
        }
        onLoadFailed: error => {
            console.log("Notification cache doesn't exist, creating it");
            ToastService.show(qsTr("Notification cache doesn't exist, creating it"), qsTr("Notifications"), "dialog-information", 3000);
            setText("[]");
            root.loaded = true;
        }
    }

    Component {
        id: notifComponent

        NotificationItem {}
    }

    Component.onDestruction: {
        if (root.loaded && saveTimer.running) {
            saveTimer.stop();
            root.saveNow();
        }
        cleanupTimer.stop();
        popupModel.clear();
        centerModel.clear();
        for (const notif of notifications.slice()) {
            try {
                notif.closeQuiet();
            } catch (e) {
                console.error("Error cleaning up notification:", e);
            }
        }
    }
}
