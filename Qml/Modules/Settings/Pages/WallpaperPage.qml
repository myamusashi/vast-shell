pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Components.Tooltip
import qs.Modules.Drawers.BottomDrawers.WallpaperSelector
import qs.Components.Input
import qs.Services.Theme
import qs.Services.Wallpaper

import "../Components"

SettingsPageBase {
    id: root

    readonly property string currentWallpaperPreview: {
        const path = Paths.currentWallpaper;
        if (path === "")
            return "";
        if (!MediaKindUtils.isVideo(path))
            return "file://" + MediaKindUtils.staticPathFor(path);
        if (WallpaperService.thumbnailAvailability[path] !== true)
            return "";
        return `file://${MediaKindUtils.videoThumbnailPathFor(path)}?v=${WallpaperService.thumbnailVersion}`;
    }

    Component.onCompleted: {
        WallpaperService.wallpaperType = MediaKindUtils.isVideo(Paths.currentWallpaper) ? 1 : 0;
        Qt.callLater(() => wallpaperCarousel.selectCurrentWallpaper());
    }

    SettingsCard {
        Layout.fillWidth: true
        showTitle: false
        title: qsTr("Wallpaper Picker")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialTextField {
                compact: true
                leadingIcon.size: Appearance.fonts.size.large
                Layout.fillWidth: true
                leadingIcon.themedIcon: IconMap.search
                placeholderText: qsTr("Search wallpapers…")
                Component.onCompleted: text = WallpaperFilesModel.searchQuery
                onTextEdited: {
                    WallpaperFilesModel.searchQuery = text;
                    wallpaperCarousel.currentIndex  = 0;
                }
            }

            ConnectedButtonGroup {
                compact: true
                currentIndex: WallpaperService.wallpaperType
                model: [qsTr("Static"), qsTr("Video")]
                onClicked: index => {
                    WallpaperService.wallpaperType = index;
                    Qt.callLater(() => wallpaperCarousel.selectCurrentWallpaper());
                }
            }
        }

        FileDialog {
            id: pickWallpaperDialog

            nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.gif", "*.bmp", "*.svg", "*.webp", "*.mp4", "*.mkv", "*.webm", "*.mov", "*.avi", "*.m4v"]
            onFileSelected: path => Quickshell.execDetached({
                    command: ["vastctl", "wallpaper", "set", path]
                })
        }

        WallpaperCarousel {
            id: wallpaperCarousel

            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(160, Math.min(280, Math.round(root.viewportHeight * 0.36)))
            applyOnClick: true
            closeDrawerOnEscape: false
            controller: WallpaperService
            thumbnailAvailability: WallpaperService.thumbnailAvailability
            visibleWallpapers: WallpaperService.visibleWallpapers
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            // qmlformat off
            readonly property list<color> palettePreviewColors: [
                ColorsService.m3Colors.m3Primary,
                ColorsService.m3Colors.m3PrimaryContainer,
                ColorsService.m3Colors.m3Secondary,
                ColorsService.m3Colors.m3SecondaryContainer,
                ColorsService.m3Colors.m3Tertiary,
                ColorsService.m3Colors.m3TertiaryContainer,
            ]
            // qmlformat on

            Repeater {
                model: parent.palettePreviewColors
                delegate: Rectangle {
                    id: swatch

                    required property int   index
                    required property color modelData

                    readonly property var   roleNames: [qsTr("Primary"), qsTr("Primary Container"), qsTr("Secondary"), qsTr("Secondary Container"), qsTr("Tertiary"), qsTr("Tertiary Container")]

                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    color: modelData
                    radius: Appearance.rounding.small

                    Tooltip {
                        anchorItem: swatch
                        text: `${swatch.roleNames[swatch.index] ?? ""} (${swatch.modelData.toString().toUpperCase()})`
                    }
                }
            }

            StyledText {
                Layout.leftMargin: Appearance.margin.small
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.small
                text: wallpaperCarousel.count > 0 ? (wallpaperCarousel.currentIndex + 1) + " / " + wallpaperCarousel.count : "0 / 0"
                visible: wallpaperCarousel.count > 0
            }

            ExtendedFloatingButton {
                compact: true
                icon.name: "image"
                text: qsTr("Browse…")
                textColor: ColorsService.m3Colors.m3OnSecondaryContainer
                color: ColorsService.m3Colors.m3SecondaryContainer
                onClicked: pickWallpaperDialog.openFileDialog()
            }
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: qsTr("Image Sourcing")

        SettingsGrid {

            SettingRow {
                label: qsTr("Enable Wallpaper")

                SettingsSwitch {
                    checked: Configs.wallpaper.enabledWallpaper
                    onCheckedChanged: Configs.wallpaper.enabledWallpaper = checked
                }
            }

            SettingRow {
                label: qsTr("Wallpaper Live Preview")

                SettingsSwitch {
                    checked: Configs.wallpaper.livePreview
                    onCheckedChanged: Configs.wallpaper.livePreview = checked
                }
            }
        }

        SettingRow {
            searchKey: "Wallpaper Directory Path"
            searchKeywords: ["Wallpaper Directory Path"]
            label: qsTr("Wallpaper folder")

            MaterialTextField {
                id: wallpaperDirField

                compact: true
                Layout.preferredWidth: 280
                text: Configs.wallpaper.wallpaperDir
                onTextChanged: Configs.wallpaper.wallpaperDir = text

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        wallpaperDirField.forceActiveFocus();
                        fileDialog.openFileDialog();
                    }
                }
            }

            FileDialog {
                id: fileDialog

                foldersOnly: true
                selectFolder: true
                showHidden: true
                onFileSelected: path => Configs.wallpaper.wallpaperDir = path
            }
        }

        SettingRow {
            description: qsTr("Number of wallpapers to keep in the picker.")
            searchKey: "Loaded Wallpaper Count"
            searchKeywords: ["Loaded Wallpaper Count"]
            label: qsTr("Carousel size")

            SettingsValueSlider {
                from: 1
                snapEnabled: true
                stepSize: 1
                to: 10
                value: Configs.wallpaper.visibleWallpaper
                onMoved: Configs.wallpaper.visibleWallpaper = value
            }
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        collapsible: true
        summary: Configs.wallpaper.transition + " · " + Configs.wallpaper.transitionDuration + " ms"
        title: qsTr("Transitions & Performance")

        SettingRow {
            searchKey: "Transition Animation Mode"
            searchKeywords: ["Transition Animation Mode"]
            label: qsTr("Transition")

            SplitButton {
                readonly property int selectedIndex: model.findIndex(entry => entry.display === Configs.wallpaper.transition)

                compact: true
                currentIndex: selectedIndex
                icon.name: "transition_chop"
                model: [
                    {
                        display: "none"
                    },
                    {
                        display: "random"
                    },
                    {
                        display: "fade"
                    },
                    {
                        display: "wipedown"
                    },
                    {
                        display: "circle"
                    },
                    {
                        display: "dissolve"
                    },
                    {
                        display: "splitH"
                    },
                    {
                        display: "slideup"
                    },
                    {
                        display: "pixelate"
                    },
                    {
                        display: "diagonal"
                    },
                    {
                        display: "box"
                    },
                    {
                        display: "roll"
                    },
                    {
                        display: "hexTile"
                    }
                ]
                text: model[selectedIndex]?.display ?? Configs.wallpaper.transition
                textRole: "display"
                onMenuItemActivated: index => Configs.wallpaper.transition = model[index].display
            }
        }

        SettingRow {
            description: qsTr("Uses fewer resources on slower devices.")
            searchKey: "Transition Low Performance Priority"
            searchKeywords: ["Transition Low Performance Priority"]
            label: qsTr("Reduce transition quality")

            SettingsSwitch {
                checked: Configs.wallpaper.transitionLowPerfMode
                onCheckedChanged: Configs.wallpaper.transitionLowPerfMode = checked
            }
        }

        SettingRow {
            searchKey: "Transition Duration (ms)"
            searchKeywords: ["Transition Duration (ms)"]
            label: qsTr("Duration")

            SettingsValueSlider {
                suffix: " ms"
                from: 100
                stepSize: 50
                to: 2000
                value: Configs.wallpaper.transitionDuration
                onMoved: Configs.wallpaper.transitionDuration = value
            }
        }
    }
}
