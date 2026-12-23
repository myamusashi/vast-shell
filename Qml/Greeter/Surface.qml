pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtMultimedia
import Vast.Color

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Greeter
import qs.Services.Theme
import qs.Services.Wallpaper

WlSessionLockSurface {
    id: root

    required property Auth          auth
    required property GreeterColors greeterColors
    required property WlSessionLock lock

    readonly property ShellScreen   activeScreen: Quickshell.screens.find(item => item.name === root.screen?.name) ?? root.screen ?? Quickshell.screens[0] ?? null
    readonly property string        assetWallpaper: Paths.projectRoot + "/Assets/images/wallpaper.png"
    readonly property url           colorSource: effectiveIsVideo ? GreeterWallpaper.colorSource(true, wallpaperPath) + `?v=${thumbnailVersion}` : effectiveWallpaper
    readonly property int           screenHeight: activeScreen && activeScreen.height > 0 ? activeScreen.height : height
    readonly property int           screenWidth: activeScreen && activeScreen.width > 0 ? activeScreen.width : width
    readonly property real          uiScale: {
        const currentScreen = activeScreen;
        if (!currentScreen)
            return 1.0;

        const shortEdge = Math.min(currentScreen.width, currentScreen.height);
        if (shortEdge <= 0)
            return 1.0;

        const devicePixelRatio = currentScreen.devicePixelRatio > 0 ? currentScreen.devicePixelRatio : 1.0;
        const logicalDensity   = currentScreen.logicalPixelDensity > 0 ? currentScreen.logicalPixelDensity : (currentScreen.physicalPixelDensity > 0 ? currentScreen.physicalPixelDensity / devicePixelRatio : 0);

        if (logicalDensity <= 0)
            return Math.max(0.72, Math.min(1.15, 1.0 / devicePixelRatio));

        const logicalShortEdgeMm = shortEdge / logicalDensity;
        return Math.max(0.72, Math.min(1.15, logicalShortEdgeMm / 285.0));
    }
    readonly property bool          useVideoWallpaper: configLoaded ? configUseVideo : false
    readonly property string        wallpaperPath: useVideoWallpaper ? (configLoaded ? configVideoPath : "/etc/vast-shell/wallpaper.mp4") : (configLoaded ? configStaticPath : "/etc/vast-shell/wallpaper.png")

    property bool                   configLoaded: false
    property string                 configStaticPath: ""
    property bool                   configUseVideo: false
    property string                 configVideoPath: ""
    property bool                   effectiveIsVideo: useVideoWallpaper
    property url                    effectiveWallpaper: GreeterWallpaper.effectiveWallpaper(useVideoWallpaper, wallpaperPath, wallpaperPath)
    property bool                   islandExpanded: false
    property var                    pendingPowerAction: null
    property int                    thumbnailVersion: 0

    signal                          exitCompleted

    function                        playEntrance() {
        exitSequence.stop();
        islandExpanded          = false;
        pendingPowerAction      = null;
        backgroundLayer.opacity = 0;
        backgroundLayer.scale   = 1.0;
        dynamicIsland.opacity   = 0;
        userCard.opacity        = 0;
        userCard.scale          = 1.0;
        entranceSequence.restart();
    }

    function                        playExit() {
        entranceSequence.stop();
        islandExpanded     = false;
        pendingPowerAction = null;
        exitSequence.restart();
    }

    function                        refreshVideoColorSource() {
        if (!root.useVideoWallpaper || root.greeterColors.systemColorsLoaded)
            return;
        ThumbnailQueueService.generate(root.wallpaperPath, GreeterWallpaper.thumbnailFor(root.wallpaperPath), (path, thumbnailPath) => {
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

    function                        scaled(value) {
        return Math.max(1, Math.round(value * uiScale));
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
        colorMode: ColorsService.modeEnum(ColorsService.configuredMode)
        scheme: ColorsService.schemeEnum(Configs.colors.scheme)
        source: root.greeterColors.systemColorsLoaded ? "" : root.colorSource
        tintedSurfaces: Configs.colors.tintedSurfaces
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
        z: 0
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
                color: ColorsService.m3Colors.m3Surface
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

    MouseArea {
        anchors.fill: parent
        z: 1
        onClicked: {
            if (root.islandExpanded)
                root.islandExpanded = false;
            userCard.focusPasswordInput();
        }
    }

    GreeterDynamicIsland {
        id: dynamicIsland

        expanded: root.islandExpanded
        greeterColors: root.greeterColors
        opacity: 0
        screenHeight: root.screenHeight
        screenWidth: root.screenWidth
        uiScale: root.uiScale
        z: 4
        onExpandedRequested: value => root.islandExpanded = value
        onInteractionCompleted: userCard.focusPasswordInput()
        onPowerActionRequested: (title, bodyText, confirmText, iconName, destructive, commandArgs) => {
            root.pendingPowerAction = {
                title: title,
                bodyText: bodyText,
                confirmText: confirmText,
                iconName: iconName,
                destructive: destructive,
                commandArgs: commandArgs
            };
        }

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: root.scaled(Appearance.margin.large * 1.5)
        }
    }

    UserCard {
        id: userCard

        anchors.centerIn: parent
        auth: root.auth
        greeterColors: root.greeterColors
        islandExpanded: root.islandExpanded
        opacity: 0
        screenHeight: root.screenHeight
        screenWidth: root.screenWidth
        uiScale: root.uiScale
        z: 2
        onCollapseIslandRequested: root.islandExpanded = false
    }

    GreeterConfirmDialog {
        actionIcon: root.pendingPowerAction?.iconName ?? "power_settings_new"
        bodyText: root.pendingPowerAction?.bodyText ?? ""
        confirmText: root.pendingPowerAction?.confirmText ?? qsTr("Confirm")
        destructive: root.pendingPowerAction?.destructive ?? false
        greeterColors: root.greeterColors
        open: root.pendingPowerAction !== null
        screenHeight: root.screenHeight
        screenWidth: root.screenWidth
        title: root.pendingPowerAction?.title ?? ""
        uiScale: root.uiScale
        z: 500
        onAccepted: {
            const action            = root.pendingPowerAction;
            root.pendingPowerAction = null;
            if (action && action.commandArgs) {
                Quickshell.execDetached({
                    command: action.commandArgs
                });
            }
            userCard.focusPasswordInput();
        }
        onRejected: {
            root.pendingPowerAction = null;
            userCard.focusPasswordInput();
        }
    }

    ParallelAnimation {
        id: entranceSequence

        onFinished: userCard.focusPasswordInput()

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
            target: dynamicIsland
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
                target: dynamicIsland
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
