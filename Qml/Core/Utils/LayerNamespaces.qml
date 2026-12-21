pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property string drawers: "shell:drawers"
    readonly property string dynamicIsland: "shell:dynamicIsland"
    readonly property string overview: "shell:overview"
    readonly property var    ownNamespaces: [root.drawers, root.wallpaper, root.dynamicIsland, root.screenshotOverlay, root.overview, root.pinentryPrompt, root.sharePicker]
    readonly property string pinentryPrompt: "shell:pinentry-prompt"
    readonly property string screenshotOverlay: "shell:screenshot-overlay"
    readonly property string sharePicker: "shell:share-picker"
    readonly property string wallpaper: "shell:wallpaper"
}
