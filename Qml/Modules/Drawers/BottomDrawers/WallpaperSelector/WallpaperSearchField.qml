pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.States
import qs.Components.Input
import qs.Services.Wallpaper

MaterialTextField {
    id: root

    required property var carousel
    required property var controller

    function              selectCurrentWallpaper(): void {
        if (!carousel || carousel.count === 0 || !controller)
            return;
        const list         = controller.visibleWallpapers ?? [];
        const selectedPath = list[carousel.currentIndex];
        if (selectedPath === undefined)
            return;
        if (MediaKindUtils.isVideo(selectedPath))
            controller.setVideoWallpaper(selectedPath);
        else
            controller.setWallpaper(selectedPath, selectedPath);
    }

    label: qsTr("Search wallpapers")
    Component.onCompleted: text = WallpaperFilesModel.searchQuery
    Keys.onEscapePressed: GlobalStates.closePanel("wallpaperSwitcher")
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down) {
            carousel.moveCurrentIndex(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            carousel.moveCurrentIndex(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            carousel.moveCurrentIndex(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Left) {
            carousel.moveCurrentIndex(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            controller.wallpaperType = (controller.wallpaperType + (event.key === Qt.Key_Tab ? 1 : -1) + 2) % 2;
            Qt.callLater(() => carousel.selectCurrentWallpaper());
            event.accepted = true;
        }
    }
    onAccepted: selectCurrentWallpaper()
    onTextChanged: {
        WallpaperFilesModel.searchQuery = text;
        if (carousel && carousel.count > 0)
            carousel.currentIndex = 0;
    }
}
