pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import QtMultimedia

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wallpaper

WlSessionLockSurface {
    id: root

    required property WlSessionLock lock
    required property Pam           pam

    readonly property bool          hasOpenOverlay: islandExpanded || bottomItem.mediaExpanded
    readonly property bool          isVideoWallpaper: MediaKindUtils.isVideo(Paths.currentWallpaper)
    readonly property list<string>  maskChars: ["║", "║▌█", "║▌", "▌│", "█║", "𝄂▌║", "▌│", "█║", "𝄂▌║"]
    readonly property color         maskColor: {
        if (root.showErrorMessage)
            return ColorsService.m3Colors.m3Error;
        if (root.pam?.isUnlock ?? false)
            return ColorsService.m3Colors.m3Green;
        if (root.pam?.unlockInProgress ?? false)
            return ColorsService.m3Colors.m3OnSurface;
        if (root.inputBuffer.length > 0)
            return ColorsService.m3Colors.m3Primary;
        return ColorsService.m3Colors.m3OnSurface;
    }
    readonly property bool          playLiveVideo: root.isVideoWallpaper && Configs.lockscreen.playVideoWallpaper
    readonly property string        staticWallpaperSource: {
        if (root.playLiveVideo || Paths.currentWallpaper === "")
            return "";
        if (root.isVideoWallpaper)
            return "file://" + MediaKindUtils.videoThumbnailPathFor(Paths.currentWallpaper) + "?v=" + WallpaperService.thumbnailVersion;
        const resolvedPath = MediaKindUtils.staticPathFor(Paths.currentWallpaper);
        return resolvedPath.startsWith("file://") ? resolvedPath : "file://" + resolvedPath;
    }
    readonly property string        videoWallpaperSource: {
        if (!root.playLiveVideo || Paths.currentWallpaper === "")
            return "";
        return Paths.currentWallpaper.startsWith("file://") ? Paths.currentWallpaper : "file://" + Paths.currentWallpaper;
    }

    property string                 inputBuffer: ""
    property bool                   isAllSelected: false
    property bool                   isClosing: false
    property bool                   islandExpanded: false
    property string                 maskedBuffer: ""
    property var                    maskEntries: []
    property bool                   showErrorMessage: false
    property bool                   zoomedIn: false

    signal                          fadeOutCompleted

    function                        closeAllOverlays() {
        islandExpanded = false;
        bottomItem.closePopups();
    }

    function                        jitterMaskEntry() {
        if (root.maskEntries.length === 0)
            return;
        const idx      = Math.floor(Math.random() * root.maskEntries.length);
        const oldEntry = root.maskEntries[idx];
        const newEntry = root.randomMaskEntry();
        let unitOffset = 0;
        for (let i = 0; i < idx; i++)
            unitOffset += root.maskEntries[i].length;
        root.maskEntries[idx] = newEntry;
        root.maskedBuffer     = root.maskedBuffer.substring(0, unitOffset) + newEntry + root.maskedBuffer.substring(unitOffset + oldEntry.length);
    }

    function                        popMaskEntry() {
        if (root.maskEntries.length === 0)
            return;
        const entry       = root.maskEntries.pop();
        root.maskedBuffer = root.maskedBuffer.substring(0, root.maskedBuffer.length - entry.length);
    }

    function                        pushMaskEntry(entry) {
        root.maskEntries.push(entry);
        root.maskedBuffer += entry;
    }

    function                        randomMaskEntry() {
        return root.maskChars[Math.floor(Math.random() * root.maskChars.length)];
    }

    function                        restorePasswordFocus() {
        rectSurface.forceActiveFocus();
    }

    color: "transparent"
    onInputBufferChanged: {
        var diff = inputBuffer.length - maskEntries.length;
        var grew = diff > 0;
        while (diff > 0) {
            root.pushMaskEntry(root.randomMaskEntry());
            diff--;
        }
        while (diff < 0) {
            root.popMaskEntry();
            diff++;
        }
        isAllSelected = false;
        if (grew && inputBuffer.length > 0 && !zoomedIn) {
            zoomedIn = true;
            Quickshell.execDetached({
                command: ["hyprctl", "eval", `
                    local monitors = hl.get_monitors()
                    local activeMonitor = monitors[1]

                    for _, monitor in ipairs(monitors) do
                        if monitor.focused then
                            activeMonitor = monitor
                        end
                    end

                    local logicalWidth = activeMonitor.width / activeMonitor.scale
                    local logicalHeight = activeMonitor.height / activeMonitor.scale

                    local centerX = activeMonitor.x + logicalWidth / 2
                    local centerY = activeMonitor.y + logicalHeight / 2

                    hl.dispatch(hl.dsp.cursor.move({ x = centerX, y = centerY }))
                    hl.config({ cursor = { zoom_factor = 1.2 } })
                `]
            });
        }
    }

    Connections {

        function onUnlock(): void {
            if (root.isClosing)
                return;
            root.isClosing = true;
            root.closeAllOverlays();
            lockSequence.stop();
            unlockSequence.start();
        }

        target: root.lock
    }

    Connections {

        function onShowFailureChanged() {
            if (root.pam.showFailure) {
                root.showErrorMessage = true;
                root.inputBuffer      = "";
                root.maskEntries      = [];
                root.maskedBuffer     = "";
                root.zoomedIn         = false;
                Quickshell.execDetached({
                    command: ["hyprctl", "reload"]
                });
                errorShakeAnimation.start();
            } else {
                root.showErrorMessage = false;
            }
        }

        enabled: root.pam !== null
        target: root.pam
    }

    StyledRect {
        id: rectSurface

        anchors.fill: parent
        color: "transparent"
        focus: true
        radius: 0
        Component.onCompleted: {
            lockSequence.start();
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.inputBuffer.length > 0) {
                    if (root.zoomedIn) {
                        Quickshell.execDetached({
                            command: ["hyprctl", "reload"]
                        });
                    }

                    root.pam.currentText = root.inputBuffer;
                    root.pam.tryUnlock();
                }
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_Backspace) {
                if (root.isAllSelected) {
                    root.inputBuffer   = "";
                    root.isAllSelected = false;
                } else if (event.modifiers & Qt.ControlModifier) {
                    const idx        = root.inputBuffer.lastIndexOf(' ');
                    root.inputBuffer = root.inputBuffer.substring(0, idx > -1 ? idx : 0);
                } else if (root.inputBuffer.length > 0) {
                    root.inputBuffer = root.inputBuffer.substring(0, root.inputBuffer.length - 1);
                }
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
                root.isAllSelected = true;
                event.accepted     = true;
                return;
            }

            if (event.key === Qt.Key_Escape) {
                if (root.hasOpenOverlay) {
                    root.closeAllOverlays();
                    event.accepted = true;
                    return;
                }

                if (root.zoomedIn) {
                    Quickshell.execDetached({
                        command: ["hyprctl", "reload"]
                    });
                }

                if (root.isAllSelected)
                    root.isAllSelected = false;
                else
                    root.inputBuffer = "";

                root.zoomedIn  = false;
                event.accepted = true;
                return;
            }

            const text = event.text;
            if (text.length === 1 && text.charCodeAt(0) >= 32) {
                if (root.isAllSelected) {
                    root.inputBuffer   = "";
                    root.isAllSelected = false;
                }
                root.inputBuffer += text;
                event.accepted = true;
            }
        }

        Item {
            id: backgroundLayer

            anchors.fill: parent
            opacity: 0
            z: 0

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
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: root.staticWallpaperSource
                    visible: !root.playLiveVideo && source !== ""
                }

                Loader {
                    active: root.playLiveVideo
                    anchors.fill: parent
                    sourceComponent: Item {
                        anchors.fill: parent

                        MediaPlayer {
                            id: lockVideoPlayer

                            audioOutput: null
                            loops: MediaPlayer.Infinite
                            source: root.videoWallpaperSource
                            videoOutput: lockVideoOutput
                            Component.onCompleted: play()
                            onSourceChanged: play()
                        }

                        VideoOutput {
                            id: lockVideoOutput

                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                    }
                }
            }

            KawaseBlur {
                anchors.fill: parent
                passes: Configs.lockscreen.blurPasses
                radius: Configs.lockscreen.blurRadius
                source: wallpaperSource
            }

            Rectangle {
                anchors.fill: parent
                color: ColorsService.m3Colors.m3Scrim
                opacity: Configs.lockscreen.scrimOpacity
            }
        }

        Item {
            id: uiContainer

            anchors.fill: parent
            opacity: 0
            z: 3

            MouseArea {
                anchors.fill: parent
                z: 0
                onClicked: {
                    if (root.hasOpenOverlay)
                        root.closeAllOverlays();
                    root.restorePasswordFocus();
                }
            }

            TopBar {
                id: topBar

                expanded: root.islandExpanded
                z: 4
                onExpandedRequested: value => root.islandExpanded = value
                onInteractionCompleted: root.restorePasswordFocus()

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: Math.round(Appearance.margin.large * 1.5)
                }
            }

            StyledText {
                id: passwordDisplay

                color: root.maskColor
                font.bold: true
                font.pixelSize: Math.round(Math.min(Appearance.fonts.size.extraLarge * 10, Math.max(96, root.height * 0.28)))
                horizontalAlignment: Text.AlignHCenter
                opacity: root.inputBuffer.length > 0 || root.showErrorMessage ? 1.0 : 0.35
                text: root.maskedBuffer.length > 0 ? root.maskedBuffer : (root.showErrorMessage ? "" : "·")
                z: 1
                Behavior on opacity {
                    NAnim {
                        duration: Appearance.animations.durations.expressiveDefaultSpatial
                        easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    }
                }
                transform: Translate {
                    id: passwordShake

                    x: 0
                }

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                }
            }

            BottomItem {
                id: bottomItem

                inputBuffer: root.inputBuffer
                isLockscreenOpen: GlobalStates.isLockscreenOpen
                pam: root.pam
                showErrorMessage: root.showErrorMessage
                z: 2
                onInteractionCompleted: root.restorePasswordFocus()
            }
        }

        SequentialAnimation {
            id: lockSequence

            NAnim {
                duration: Appearance.animations.durations.emphasizedDecel
                easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                property: "opacity"
                target: backgroundLayer
                to: 1
            }

            ParallelAnimation {

                NAnim {
                    duration: Appearance.animations.durations.expressiveDefaultSpatial
                    easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    property: "opacity"
                    target: uiContainer
                    to: 1
                }

                NAnim {
                    duration: Appearance.animations.durations.expressiveDefaultSpatial
                    easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    property: "implicitHeight"
                    target: bottomItem
                    to: 96
                }

                NAnim {
                    duration: Appearance.animations.durations.expressiveDefaultSpatial
                    easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    property: "opacity"
                    target: bottomItem.contentLayout
                    to: 1
                }
            }

            ScriptAction {
                script: {
                    GlobalStates.isLockscreenOpen = true;
                }
            }
        }

        SequentialAnimation {
            id: unlockSequence

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: 18
            }

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: -18
            }

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: 12
            }

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: -12
            }

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: -6
            }

            NAnim {
                duration: 100
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                property: "rotation"
                target: bottomItem.lockIcon
                to: 0
            }

            ScriptAction {
                script: {
                    bottomItem.lockIcon.color = ColorsService.m3Colors.m3Green;
                    bottomItem.iconName       = "lock_open_right";
                }
            }

            PauseAnimation {
                duration: Appearance.animations.durations.emphasized
            }

            ParallelAnimation {

                NAnim {
                    duration: Appearance.animations.durations.emphasizedAccel
                    easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
                    property: "opacity"
                    target: uiContainer
                    to: 0
                }

                NAnim {
                    duration: Appearance.animations.durations.emphasizedAccel
                    easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
                    property: "implicitHeight"
                    target: bottomItem
                    to: 0
                }

                NAnim {
                    duration: Appearance.animations.durations.emphasizedAccel
                    easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
                    property: "opacity"
                    target: bottomItem.contentLayout
                    to: 0
                }
            }

            NAnim {
                duration: Appearance.animations.durations.emphasizedAccel
                easing.bezierCurve: Appearance.animations.curves.emphasizedAccel
                property: "opacity"
                target: backgroundLayer
                to: 0
            }

            ScriptAction {
                script: {
                    root.inputBuffer  = "";
                    root.maskEntries  = [];
                    root.maskedBuffer = "";
                    root.zoomedIn     = false;
                    root.fadeOutCompleted();
                }
            }
        }

        SequentialAnimation {
            id: errorShakeAnimation

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: 12
            }

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: -12
            }

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: 8
            }

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: -8
            }

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: 4
            }

            NAnim {
                duration: 50
                property: "x"
                target: passwordShake
                to: 0
            }
        }

        Timer {
            id: jitterTimer

            interval: 2500
            repeat: true
            running: root.inputBuffer.length > 0
            onTriggered: root.jitterMaskEntry()
        }

        CapsLockPopup {
            anchors.centerIn: parent
            z: 999
        }
    }
}
