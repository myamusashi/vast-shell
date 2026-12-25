pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Core.Configs
import qs.Greeter
import qs.Services.Theme
import qs.Core.Utils

import "../Components"

SettingsPageBase {
    id: page

    property bool videoUploadMode: false

    SettingsCard {
        Layout.fillWidth: true
        title: qsTr("Greeter Wallpaper")

        SettingRow {
            label: qsTr("Wallpaper type")

            SplitButton {
                id: wallpaperButton

                readonly property int selectedIndex: GreetConfigs.greeterConfig.useVideoWallpaper ? 0 : 1

                compact: true
                currentIndex: selectedIndex
                icon.name: "wallpaper"
                model: [
                    {
                        display: "Video"
                    },
                    {
                        display: "Static"
                    }
                ]
                text: model[selectedIndex] ? model[selectedIndex].display : ""
                textRole: "display"
                onClicked: wallpaperButton.openMenu()
                onMenuItemActivated: index => GreetConfigs.setUseVideoWallpaper(index === 0)
            }
        }

        SettingRow {
            label: qsTr("Upload wallpaper")

            ExtendedFloatingButton {
                compact: true
                icon.name: "image"
                text: qsTr("Upload static")
                textColor: ColorsService.m3Colors.m3OnSecondaryContainer
                color: ColorsService.m3Colors.m3SecondaryContainer
                onClicked: {
                    page.videoUploadMode = false;
                    wallpaperDialog.openFileDialog();
                }
            }

            ExtendedFloatingButton {
                compact: true
                icon.name: "video_file"
                text: qsTr("Upload video")
                textColor: ColorsService.m3Colors.m3OnSecondaryContainer
                color: ColorsService.m3Colors.m3SecondaryContainer
                onClicked: {
                    page.videoUploadMode = true;
                    wallpaperDialog.openFileDialog();
                }
            }

            FileDialog {
                id: wallpaperDialog

                nameFilters: page.videoUploadMode ? ["*.mp4", "*.mkv", "*.webm", "*.mov", "*.avi"] : ["*.png", "*.jpg", "*.jpeg", "*.webp"]
                onFileSelected: path => {
                    if (page.videoUploadMode)
                        GreetConfigs.uploadVideo(path);
                    else
                        GreetConfigs.uploadStatic(path);
                }
            }
        }

        SettingRow {
            label: qsTr("Preview")

            ClippingRectangle {
                implicitWidth: Math.round(implicitHeight * 16 / 9)
                implicitHeight: Math.max(120, Math.min(220, Math.round(page.viewportHeight * 0.36)))
                radius: Appearance.rounding.normal

                Image {
                    id: previewImage

                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: GreeterWallpaper.colorSource(GreetConfigs.greeterConfig.useVideoWallpaper, GreetConfigs.greeterConfig.videoWallpaper, GreetConfigs.greeterConfig.staticWallpaper) + "?v=" + GreetConfigs.thumbnailVersion
                    sourceSize: Qt.size(400, 225)
                    visible: status === Image.Ready
                    onStatusChanged: {
                        if (status === Image.Error && GreetConfigs.greeterConfig.useVideoWallpaper)
                            GreetConfigs.regenerateVideoThumbnail();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: ColorsService.m3Colors.m3SurfaceContainerHigh
                    visible: !previewImage.visible

                    Icon {
                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.extraLarge
                        themedIcon: IconMap.image
                    }

                    StyledText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 28
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("Preview not available yet")
                    }
                }
            }
        }
    }
}
