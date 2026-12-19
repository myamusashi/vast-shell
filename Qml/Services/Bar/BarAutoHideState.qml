pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Core.States
import qs.Services.Hyprland

Scope {
    id: root

    required property bool        barHovered
    required property bool        keepOpen
    required property ShellScreen monitor
    required property bool        onFocusedMonitor

    readonly property bool        autoHideEnabled: Configs.bar.autoHideBar
    readonly property bool        barEffectiveOpen: {
        if (!root.onFocusedMonitor)
            return false;
        if (!root.autoHideEnabled)
            return GlobalStates.isBarOpen;
        return !root.hasToplevels || root.hovered || root.grace || root.keepOpen;
    }
    readonly property bool        hasToplevels: HyprlandService.workspaceHasTilingOrMaximizedToplevel(root.monitor)
    readonly property bool        hovered: root.sensorHovered || root.barHovered

    property bool                 grace: false
    property bool                 sensorHovered: false

    function                      setSensorHovered(inside: bool): void {
        root.sensorHovered = inside;
        root.syncGrace();
    }

    function                      syncGrace(): void {
        if (root.hovered || root.keepOpen) {
            closeTimer.stop();
            root.grace = false;
        } else if (root.autoHideEnabled && root.hasToplevels) {
            root.grace = true;
            closeTimer.restart();
        }
    }

    onBarHoveredChanged: root.syncGrace()
    onKeepOpenChanged: root.syncGrace()

    Timer {
        id: closeTimer

        interval: Appearance.animations.durations.normal
        onTriggered: {
            if (!root.hovered && !root.keepOpen)
                root.grace = false;
        }
    }
}
