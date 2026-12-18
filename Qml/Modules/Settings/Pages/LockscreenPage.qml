pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wallpaper

import "../Components"

SettingsPageBase {
    id: root

    readonly property bool   currentIsVideo: MediaKindUtils.isVideo(Paths.currentWallpaper)
    readonly property string sourcePreview: {
        if (Paths.currentWallpaper === "")
            return "";
        if (currentIsVideo)
            return "file://" + MediaKindUtils.videoThumbnailPathFor(Paths.currentWallpaper) + "?v=" + WallpaperService.thumbnailVersion;
        const resolvedPath = MediaKindUtils.staticPathFor(Paths.currentWallpaper);
        return resolvedPath.startsWith("file://") ? resolvedPath : "file://" + resolvedPath;
    }

    pageTitle: qsTr("Lockscreen")

    SettingsCard {
        title: qsTr("Preview")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 140
                clip: true
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                radius: Appearance.rounding.small

                Image {
                    id: previewSourceImage

                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: root.sourcePreview
                    sourceSize: Qt.size(480, 270)
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Source")

                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        margins: Appearance.margin.small
                        right: parent.right
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 140
                clip: true
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                radius: Appearance.rounding.small

                KawaseBlur {
                    anchors.fill: parent
                    passes: Configs.lockscreen.blurPasses
                    radius: Configs.lockscreen.blurRadius
                    source: root.sourcePreview !== "" ? previewSourceImage : null
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Kawase Blur")

                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        margins: Appearance.margin.small
                        right: parent.right
                    }
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Background & Blur")

        SettingRow {
            description: qsTr("Kawase blur strength applied to the lockscreen wallpaper. Set to 0 to disable blur.")
            label: qsTr("Blur radius:")

            StyledSlider {
                Layout.preferredWidth: 200
                from: 0
                showValuePopup: true
                stepSize: 1
                to: 64
                value: Configs.lockscreen.blurRadius
                onMoved: Configs.lockscreen.blurRadius = value
            }
        }

        SettingRow {
            description: qsTr("Number of downsample/upsample Kawase passes. Higher values produce a wider, smoother blur.")
            label: qsTr("Blur passes:")

            StyledSlider {
                Layout.preferredWidth: 200
                enabled: Configs.lockscreen.blurRadius > 0
                from: 1
                showValuePopup: true
                snapEnabled: true
                stepSize: 1
                to: 4
                value: Configs.lockscreen.blurPasses
                onMoved: Configs.lockscreen.blurPasses = value
            }
        }

        SettingRow {
            description: qsTr("Play live video wallpapers on the lockscreen instead of blurring the static thumbnail.")
            label: qsTr("Play video wallpaper:")

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: Configs.lockscreen.playVideoWallpaper
                onToggled: Configs.lockscreen.playVideoWallpaper = checked
            }
        }
    }
}
