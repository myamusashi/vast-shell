pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Io
import Quickshell.Wayland
import QtMultimedia
import Vast.Utils

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.Lock as Lock
import qs.Services

WlSessionLockSurface {
    id: root

    required property Auth          auth
    required property GreeterColors greeterColors
    required property WlSessionLock lock

    readonly property string        assetWallpaper: Paths.projectRoot + "/Assets/images/wallpaper.png"
    readonly property url           colorSource: effectiveIsVideo ? GreeterWallpaper.colorSource(true, wallpaperPath) + `?v=${thumbnailVersion}` : effectiveWallpaper
    readonly property bool          useVideoWallpaper: configLoaded ? configUseVideo : false
    readonly property string        wallpaperPath: useVideoWallpaper ? (configLoaded ? configVideoPath : "/etc/vast-shell/wallpaper.mp4") : (configLoaded ? configStaticPath : "/etc/vast-shell/wallpaper.png")

    property bool                   configLoaded: false
    property string                 configStaticPath: ""
    property bool                   configUseVideo: false
    property string                 configVideoPath: ""
    property bool                   effectiveIsVideo: useVideoWallpaper
    property url                    effectiveWallpaper: GreeterWallpaper.effectiveWallpaper(useVideoWallpaper, wallpaperPath, wallpaperPath)
    property int                    thumbnailVersion: 0

    signal                          exitCompleted

    function                        playEntrance() {
        exitSequence.stop();
        backgroundLayer.opacity = 0;
        backgroundLayer.scale   = 1.0;
        statusBar.opacity       = 0;
        clockColumn.opacity     = 0;
        userCard.opacity        = 0;
        userCard.scale          = 1.0;
        powerMenu.opacity       = 0;
        entranceSequence.restart();
    }

    function                        playExit() {
        entranceSequence.stop();
        exitSequence.restart();
    }

    function                        refreshVideoColorSource() {
        if (!root.useVideoWallpaper || root.greeterColors.systemColorsLoaded)
            return;
        ThumbnailQueue.generate(root.wallpaperPath, GreeterWallpaper.thumbnailFor(root.wallpaperPath), (path, thumbnailPath) => {
            if (path !== root.wallpaperPath)
                return;
            if (thumbnailPath !== "")
                root.thumbnailVersion++;
        });
    }

    function                        resetEffectiveWallpaper() {
        if (!root.useVideoWallpaper) {
            root.effectiveIsVideo   = false;
            root.effectiveWallpaper = GreeterWallpaper.effectiveWallpaper(root.useVideoWallpaper, root.wallpaperPath, root.wallpaperPath);
            return;
        }
        root.effectiveWallpaper = GreeterWallpaper.effectiveWallpaper(root.useVideoWallpaper, root.wallpaperPath, root.wallpaperPath);
        root.effectiveIsVideo   = true;
        root.refreshVideoColorSource();
    }

    color: "#000000"
    Component.onCompleted: {
        playEntrance();
    }

    FileView {
        path: GreeterWallpaper.configFilePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const config          = GreeterWallpaper.loadConfig(text());
                root.configUseVideo   = config.useVideoWallpaper;
                root.configStaticPath = config.staticWallpaper;
                root.configVideoPath  = config.videoWallpaper;
                root.configLoaded     = true;
                root.resetEffectiveWallpaper();
            } catch (error) {}
        }
    }

    Connections {

        function onLockedChanged() {
            if (root.lock.locked)
                root.playEntrance();
        }

        target: root.lock
    }

    Connections {

        function onLaunchReady() {
            root.playExit();
        }

        target: root.auth
    }

    ColorMaterial {
        darkMode: Configs.colors.isDarkMode
        scheme: Colours.schemeEnum(Configs.colors.scheme)
        source: root.greeterColors.systemColorsLoaded ? "" : root.colorSource
        onColorsChanged: {
            if (ready)
                root.greeterColors.setDynamicPalette(colors);
        }
    }

    Item {
        id: backgroundLayer

        anchors.fill: parent
        opacity: 0
        scale: 1.0
        transformOrigin: Item.Center
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.expressiveDefaultSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            }
        }
        Behavior on scale {
            NAnim {
                duration: Appearance.animations.durations.expressiveDefaultSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            }
        }

        Item {
            id: wallpaperSource

            anchors.fill: parent
            visible: false

            Rectangle {
                anchors.fill: parent
                color: Colours.m3Colors.m3Surface
            }

            Image {
                anchors.fill: parent
                asynchronous: true
                cache: true
                fillMode: Image.PreserveAspectCrop
                source: root.effectiveIsVideo ? "" : root.effectiveWallpaper
            }

            Image {
                id: staticProbe

                source: root.useVideoWallpaper ? "" : GreeterWallpaper.effectiveWallpaper(false, root.wallpaperPath, root.wallpaperPath)
                visible: false
                onStatusChanged: {
                    if (root.useVideoWallpaper)
                        return;
                    if (status === Image.Ready)
                        root.effectiveWallpaper = GreeterWallpaper.effectiveWallpaper(false, root.wallpaperPath, root.wallpaperPath);
                    else if (status === Image.Error)
                        root.effectiveWallpaper = root.assetWallpaper;
                    root.effectiveIsVideo = false;
                }
            }

            MediaPlayer {
                id: videoPlayer

                loops: MediaPlayer.Infinite
                source: root.useVideoWallpaper ? GreeterWallpaper.effectiveWallpaper(true, root.wallpaperPath, root.wallpaperPath) : ""
                videoOutput: wallpaperVideoOutput
                onMediaStatusChanged: {
                    if (!root.useVideoWallpaper)
                        return;
                    if (mediaStatus === MediaPlayer.LoadedMedia) {
                        root.effectiveWallpaper = GreeterWallpaper.effectiveWallpaper(true, root.wallpaperPath, root.wallpaperPath);
                        root.effectiveIsVideo   = true;
                        play();
                    } else if (mediaStatus === MediaPlayer.InvalidMedia) {
                        root.effectiveWallpaper = root.assetWallpaper;
                        root.effectiveIsVideo   = false;
                    }
                }
            }

            VideoOutput {
                id: wallpaperVideoOutput

                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
                visible: root.useVideoWallpaper
            }
        }

        KawaseBlur {
            anchors.fill: parent
            passes: 3
            radius: 18
            source: wallpaperSource
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {

                GradientStop {
                    color: root.greeterColors.scrimTop
                    position: 0.0
                }

                GradientStop {
                    color: Qt.rgba(0, 0, 0, 0.36)
                    position: 0.5
                }

                GradientStop {
                    color: root.greeterColors.scrimBottom
                    position: 1.0
                }
            }
        }
    }

    GreeterStatusBar {
        id: statusBar

        greeterColors: root.greeterColors
        opacity: 0

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Appearance.margin.large * 1.5
        }
    }

    Column {
        id: clockColumn

        opacity: 0
        spacing: Appearance.spacing.smaller

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Appearance.margin.large * 4
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.greeterColors.overlayText
            font.pixelSize: 72
            font.weight: Font.Medium
            layer.enabled: true
            text: Qt.formatDateTime(Time.date, "HH:mm")
            layer.effect: MultiEffect {
                shadowBlur: 0.4
                shadowColor: Qt.rgba(0, 0, 0, 0.55)
                shadowEnabled: true
                shadowVerticalOffset: 2
            }
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.greeterColors.overlaySubtext
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.Medium
            layer.enabled: true
            text: Qt.formatDateTime(Time.date, "dddd, d MMMM")
            layer.effect: MultiEffect {
                shadowBlur: 0.35
                shadowColor: Qt.rgba(0, 0, 0, 0.5)
                shadowEnabled: true
                shadowVerticalOffset: 1
            }
        }
    }

    UserCard {
        id: userCard

        anchors.centerIn: parent
        auth: root.auth
        greeterColors: root.greeterColors
        opacity: 0
    }

    GreeterPowerMenu {
        id: powerMenu

        greeterColors: root.greeterColors
        opacity: 0

        anchors {
            bottom: parent.bottom
            bottomMargin: Appearance.margin.large * 2
            right: parent.right
            rightMargin: Appearance.margin.large * 2
        }
    }

    Lock.CapsLockPopup {
        anchors.centerIn: parent
        z: 999
    }

    ParallelAnimation {
        id: entranceSequence

        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            property: "opacity"
            target: backgroundLayer
            to: 1
        }

        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            property: "opacity"
            target: statusBar
            to: 1
        }

        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            property: "opacity"
            target: clockColumn
            to: 1
        }

        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            property: "opacity"
            target: powerMenu
            to: 1
        }

        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
            property: "opacity"
            target: userCard
            to: 1.0
        }
    }

    SequentialAnimation {
        id: exitSequence

        ParallelAnimation {

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "opacity"
                target: backgroundLayer
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "scale"
                target: backgroundLayer
                to: 1.06
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "opacity"
                target: statusBar
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "opacity"
                target: clockColumn
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "opacity"
                target: powerMenu
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "opacity"
                target: userCard
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "scale"
                target: userCard
                to: 0.96
            }
        }

        ScriptAction {
            script: {
                if (videoPlayer.playbackState === MediaPlayer.PlayingState)
                    videoPlayer.stop();
                root.exitCompleted();
            }
        }
    }
}
