pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services.Wallpaper

Item {
    id: root

    anchors.fill: parent

    FocusCage {
        active: GlobalStates.isWallpaperSwitcherOpen && GlobalStates.keyboardFocusOwner === "wallpaperSwitcher"
        anchors.fill: parent
        anchors.margins: Appearance.spacing.normal
        defaultFocus: content.searchField
        owner: "wallpaperSwitcher"

        WallpaperSelectorContent {
            id: content

            anchors.fill: parent
            controller: WallpaperService
        }
    }
}
