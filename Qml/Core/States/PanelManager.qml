pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs

Scope {
    id: root

    readonly property var   exclusiveDrawers: ["launcher", "wallpaperSwitcher"]
    readonly property bool  isLauncherOpen: activeDrawer === "launcher"
    readonly property bool  isWallpaperSwitcherOpen: activeDrawer === "wallpaperSwitcher"
    readonly property var   panelProps: ({
            "dashboard": "isDashboardOpen",
            "session": "isSessionOpen",
            "mediaPlayer": "isMediaPlayerOpen",
            "notificationCenter": "isNotificationCenterOpen",
            "quickSettings": "isQuickSettingsOpen",
            "weather": "isWeatherPanelOpen",
            "settings": "isSettingsOpen",
            "systemMonitor": "isSystemMonitorOpen",
            "clipboard": "isClipboardOpen",
            "recordingPanel": "isRecordingPanelOpen",
            "overview": "isOverviewOpen"
        })

    property string         activeDrawer: ""
    property bool           isClipboardOpen: false
    property bool           isDashboardOpen: false
    property bool           isMediaPlayerOpen: false
    property bool           isNotificationCenterOpen: false
    property bool           isOverviewOpen: false
    property bool           isQuickSettingsOpen: false
    property bool           isRecordingPanelOpen: false
    property bool           isSessionOpen: false
    property bool           isSettingsOpen: false
    property bool           isSystemMonitorOpen: false
    property bool           isWeatherPanelOpen: false
    property list<QtObject> quickSettingsPreviews: []
    property real           reservedBottomSpace: 0

    signal                  quickSettingsDismissed

    function                closePanel(name) {
        setPanel(name, false);
    }

    function                openPanel(name) {
        setPanel(name, true);
    }

    function                setActiveDrawer(nextDrawer) {
        root.activeDrawer = nextDrawer;
    }

    function                setPanel(name, value) {
        if (name === "overview") {
            if (value && !Configs.overview.enabled)
                return;
            if (value) {
                root.activeDrawer    = "";
                root.isClipboardOpen = false;
                root.isSessionOpen   = false;
            }
            root.isOverviewOpen = value;
            return;
        }
        if (name === "clipboard" && value && !Configs.clipboard.enabled)
            return;
        if (name === "quickSettings" && !value) {
            root.isQuickSettingsOpen = false;
            root.quickSettingsDismissed();
            return;
        }
        if (root.exclusiveDrawers.includes(name)) {
            if (!value && root.activeDrawer !== name)
                return;
            setActiveDrawer(value ? name : "");
            return;
        }
        const prop = panelProps[name];
        if (prop)
            root[prop] = value;
        else
            console.warn("Unknown panel:", name);
    }

    function                setQuickSettingsPreview(owner: QtObject, shown: bool): void {
        const previews = root.quickSettingsPreviews.filter(preview => preview !== null);
        if (previews.includes(owner) === shown)
            return;
        root.quickSettingsPreviews = shown ? previews.concat([owner]) : previews.filter(preview => preview !== owner);
    }

    function                togglePanel(name) {
        if (root.exclusiveDrawers.includes(name)) {
            setPanel(name, root.activeDrawer !== name);
            return;
        }
        if (name === "quickSettings" && root.quickSettingsPreviews.some(drawer => drawer !== null)) {
            setPanel(name, false);
            return;
        }
        const prop = panelProps[name];
        if (prop)
            setPanel(name, !root[prop]);
    }

    Behavior on reservedBottomSpace {
        NumberAnimation {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            easing.type: Easing.BezierSpline
        }
    }
    onIsDashboardOpenChanged: {
        if (root.isDashboardOpen && root.isNotificationCenterOpen)
            root.isNotificationCenterOpen = false;
    }
    onIsNotificationCenterOpenChanged: {
        if (root.isNotificationCenterOpen && root.isDashboardOpen)
            root.isDashboardOpen = false;
    }

    Connections {

        function onEnabledChanged() {
            if (!Configs.clipboard.enabled)
                root.isClipboardOpen = false;
        }

        target: Configs.clipboard
    }
}
