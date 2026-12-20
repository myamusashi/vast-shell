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

    pageTitle: qsTr("Greeter")

    SettingsCard {
        Layout.fillWidth: true
        title: qsTr("Greeter Wallpaper")

        SettingRow {
            description: qsTr("Choose between video or static image for the login manager.")
            label: qsTr("Wallpaper type:")

            SplitButton {
                id: wallpaperButton

                readonly property int selectedIndex: GreetConfigs.greeterConfig.useVideoWallpaper ? 0 : 1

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
            description: qsTr("Select and upload a new greeter wallpaper file.")
            label: qsTr("Upload wallpaper:")

            ExtendedFloatingButton {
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
            description: qsTr("Live preview of the current greeter wallpaper.")
            label: qsTr("Preview:")

            ClippingRectangle {
                implicitWidth: 320
                implicitHeight: 180
                radius: Appearance.rounding.normal

                Image {
                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: GreeterWallpaper.colorSource(GreetConfigs.greeterConfig.useVideoWallpaper, GreetConfigs.greeterConfig.videoWallpaper, GreetConfigs.greeterConfig.staticWallpaper) + "?v=" + GreetConfigs.thumbnailVersion
                    sourceSize: Qt.size(320, 180)
                    visible: status === Image.Ready
                    onStatusChanged: {
                        if (status === Image.Error && GreetConfigs.greeterConfig.useVideoWallpaper)
                            GreetConfigs.regenerateVideoThumbnail();
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: ColorsService.m3Colors.m3SurfaceContainerHigh
                        visible: !parent.visible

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
}
