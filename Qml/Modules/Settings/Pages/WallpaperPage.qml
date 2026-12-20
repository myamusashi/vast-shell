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

    pageTitle: qsTr("Wallpaper Engine")
    Component.onCompleted: {
        WallpaperService.wallpaperType = MediaKindUtils.isVideo(Paths.currentWallpaper) ? 1 : 0;
        Qt.callLater(() => wallpaperCarousel.selectCurrentWallpaper());
    }

    SettingsCard {
        Layout.fillWidth: true
        title: qsTr("Wallpaper Picker")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            Icon {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.search
            }

            MaterialTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("Search wallpapers…")
                Component.onCompleted: text = WallpaperFilesModel.searchQuery
                onTextEdited: {
                    WallpaperFilesModel.searchQuery = text;
                    wallpaperCarousel.currentIndex  = 0;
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

        ConnectedButtonGroup {
            Layout.alignment: Qt.AlignHCenter
            currentIndex: WallpaperService.wallpaperType
            model: [qsTr("Static"), qsTr("Video")]
            onClicked: index => {
                WallpaperService.wallpaperType = index;
                Qt.callLater(() => wallpaperCarousel.selectCurrentWallpaper());
            }
        }

        WallpaperCarousel {
            id: wallpaperCarousel

            Layout.fillWidth: true
            Layout.minimumHeight: 180
            Layout.preferredHeight: 200
            applyOnClick: true
            closeDrawerOnEscape: false
            controller: WallpaperService
            thumbnailAvailability: WallpaperService.thumbnailAvailability
            visibleWallpapers: WallpaperService.visibleWallpapers
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignCenter
            spacing: Appearance.spacing.normal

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
                    Layout.preferredHeight: 24
                    color: modelData
                    radius: Appearance.rounding.small

                    Tooltip {
                        anchorItem: swatch
                        text: `${swatch.roleNames[swatch.index] ?? ""} (${swatch.modelData.toString().toUpperCase()})`
                    }
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.small
            text: wallpaperCarousel.count > 0 ? (wallpaperCarousel.currentIndex + 1) + " / " + wallpaperCarousel.count : "0 / 0"
            visible: wallpaperCarousel.count > 0
        }

        StyledText {
            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.5)
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            text: qsTr("Browse and set a new wallpaper image or video.")
        }

        ExtendedFloatingButton {
            icon.name: "image"
            text: qsTr("Browse…")
            textColor: ColorsService.m3Colors.m3OnSecondaryContainer
            color: ColorsService.m3Colors.m3SecondaryContainer
            onClicked: pickWallpaperDialog.openFileDialog()
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: qsTr("Image Sourcing")

        GridLayout {
            columns: 2

            SettingRow {
                description: qsTr("Show wallpaper.")
                label: qsTr("Enable Wallpaper:")

                StyledSwitch {
                    checked: Configs.wallpaper.enabledWallpaper
                    onCheckedChanged: Configs.wallpaper.enabledWallpaper = checked
                }
            }

            SettingRow {
                label: qsTr("Wallpaper Live Preview:")

                StyledSwitch {
                    checked: Configs.wallpaper.livePreview
                    onCheckedChanged: Configs.wallpaper.livePreview = checked
                }
            }
        }

        SettingRow {
            description: qsTr("Folder scanned for available wallpapers.")
            label: qsTr("Wallpaper Directory Path:")

            MaterialTextField {
                id: wallpaperDirField

                implicitWidth: 350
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
            description: qsTr("Number of wallpapers kept in the picker carousel.")
            label: qsTr("Loaded Wallpaper Count:")

            StyledSlider {
                Layout.preferredWidth: 200
                from: 1
                showValuePopup: true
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
        title: qsTr("Transitions & Performance")

        SettingRow {
            description: qsTr("Animation used when switching wallpapers.")
            label: qsTr("Transition Animation Mode:")

            SplitButton {
                readonly property int selectedIndex: model.findIndex(entry => entry.display === Configs.wallpaper.transition)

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
            description: qsTr("Reduce transition quality to improve performance on low-end hardware.")
            label: qsTr("Transition Low Performance Priority:")

            StyledSwitch {
                checked: Configs.wallpaper.transitionLowPerfMode
                onCheckedChanged: Configs.wallpaper.transitionLowPerfMode = checked
            }
        }

        SettingRow {
            description: qsTr("Duration of the wallpaper switch animation in milliseconds.")
            label: qsTr("Transition Duration (ms):")

            StyledSlider {
                Layout.preferredWidth: 200
                from: 100
                stepSize: 50
                to: 2000
                value: Configs.wallpaper.transitionDuration
                onMoved: Configs.wallpaper.transitionDuration = value
            }
        }
    }
}
