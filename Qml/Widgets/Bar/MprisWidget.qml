pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services
import qs.Components.Drawer
import qs.Widgets.Shared
import qs.Services.Theme

StyledRect {
    id: mprisRoot

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    readonly property int          activeLineIndex: LyricsService.currentLineIndex
    readonly property int          index: 0
    readonly property string       liveLyric: {
        if (!PlayersService.active || !LyricsService.synced || !LyricsService.lines)
            return "";
        const idx = LyricsService.currentLineIndex;
        if (idx < 0 || idx >= LyricsService.lines.length)
            return "";
        return (LyricsService.lines[idx]?.text ?? "").trim();
    }
    readonly property bool         positionActive: visible && displayedLyric !== ""
    readonly property real         positionMs: LyricsService.positionMs

    property bool                  compactMode: false
    property string                displayedLyric: ""
    property var                   notchController: null
    property real                  previewTargetX: 0
    property bool                  triggerHovered: false

    color: "transparent"
    implicitHeight: parent.height
    implicitWidth: rowButton.x + rowButton.implicitWidth + (artistText.visible ? Appearance.spacing.small + artistText.width : 0)
    Component.onCompleted: {
        displayedLyric = liveLyric;
        LyricsService.setPositionConsumerActive(mprisRoot, positionActive);
    }
    Component.onDestruction: LyricsService.setPositionConsumerActive(mprisRoot, false)
    onLiveLyricChanged: {
        if (liveLyric === displayedLyric)
            return;
        if (displayedLyric === "" || liveLyric === "") {
            lyricScrollAnim.stop();
            outgoingLyric.visible = false;
            incomingLyric.y       = 0;
            incomingLyric.opacity = 1;
            displayedLyric        = liveLyric;
            return;
        }
        outgoingLyric.text    = displayedLyric;
        outgoingLyric.y       = 0;
        outgoingLyric.opacity = 1;
        outgoingLyric.visible = true;
        displayedLyric        = liveLyric;
        lyricScrollAnim.restart();
    }
    onPositionActiveChanged: LyricsService.setPositionConsumerActive(mprisRoot, positionActive)
    onWidthChanged: {
        if (mprisRoot.notchController)
            mprisRoot.notchController.updateMprisAnchorX(mprisRoot.notchController.centerXOf(mprisRoot));
        else if (mprisRoot.triggerHovered)
            mprisRoot.previewTargetX = mprisRoot.mapToItem(null, mprisRoot.width / 2, 0).x; // qmllint disable
    }
    onXChanged: {
        if (mprisRoot.notchController)
            mprisRoot.notchController.updateMprisAnchorX(mprisRoot.notchController.centerXOf(mprisRoot));
        else if (mprisRoot.triggerHovered)
            mprisRoot.previewTargetX = mprisRoot.mapToItem(null, mprisRoot.width / 2, 0).x; // qmllint disable
    }

    HoverHandler {
        onHoveredChanged: {
            if (mprisRoot.notchController) {
                if (hovered)
                    mprisRoot.notchController.enterMpris(mprisRoot.notchController.centerXOf(mprisRoot));
                else
                    mprisRoot.notchController.leaveTrigger("mpris");
                return;
            }
            if (hovered)
                mprisRoot.previewTargetX = mprisRoot.mapToItem(null, mprisRoot.width / 2, 0).x; // qmllint disable
            mprisRoot.triggerHovered = hovered;
        }
    }

    MprisPreview {
        monitor: mprisRoot.monitor
        screenBorder: mprisRoot.screenBorder
        targetX: mprisRoot.previewTargetX
        triggerHovered: !mprisRoot.notchController && mprisRoot.triggerHovered
    }

    FontMetrics {
        id: lyricsMetrics

        font: incomingLyric.font
    }

    Item {
        id: lyricsBox

        readonly property int maxLyricsWidth: mprisRoot.compactMode ? Math.min(160, Math.max(70, Math.floor((mprisRoot.monitor ? mprisRoot.monitor.width : 1280) * 0.12))) : Math.min(260, Math.max(80, Math.floor((mprisRoot.monitor ? mprisRoot.monitor.width : 1280) * 0.18)))

        anchors.verticalCenter: rowButton.verticalCenter
        clip: true
        height: 20
        visible: mprisRoot.displayedLyric !== ""
        width: mprisRoot.displayedLyric !== "" ? Math.min(maxLyricsWidth, Math.ceil(lyricsMetrics.advanceWidth(mprisRoot.displayedLyric)) + Appearance.padding.small) : 0
        x: mprisRoot.compactMode ? 0 : -(width + Appearance.spacing.small)
        Behavior on width {
            NAnim {
                duration: mprisRoot.compactMode ? Appearance.animations.durations.normal : Appearance.animations.durations.small
            }
        }

        ParallelAnimation {
            id: lyricScrollAnim

            onFinished: outgoingLyric.visible = false

            NAnim {
                duration: Appearance.animations.durations.small
                from: 0
                property: "y"
                target: outgoingLyric
                to: -lyricsBox.height
            }

            NAnim {
                duration: Appearance.animations.durations.small
                from: 1
                property: "opacity"
                target: outgoingLyric
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.small
                from: lyricsBox.height
                property: "y"
                target: incomingLyric
                to: 0
            }

            NAnim {
                duration: Appearance.animations.durations.small
                from: 0
                property: "opacity"
                target: incomingLyric
                to: 1
            }
        }

        StyledText {
            id: outgoingLyric

            color: ColorsService.m3Colors.m3OnBackground
            font.pixelSize: Appearance.fonts.size.small
            height: lyricsBox.height
            opacity: 0
            verticalAlignment: Text.AlignVCenter
            visible: false
            width: lyricsBox.width
        }

        AnimatedLyricLabel {
            id: incomingLyric

            active: true
            activeColor: ColorsService.m3Colors.m3OnBackground
            font.pixelSize: Appearance.fonts.size.small
            height: lyricsBox.height
            inactiveColor: Qt.alpha(ColorsService.m3Colors.m3OnBackground, 0.45)
            positionMs: mprisRoot.positionMs
            synced: LyricsService.synced
            text: mprisRoot.displayedLyric
            width: lyricsBox.width
            words: LyricsService.wordLines[mprisRoot.activeLineIndex]?.words ?? []
            wrapMode: Text.NoWrap
            y: 0
        }
    }

    CompactIconButtonRow {
        id: rowButton

        anchors.verticalCenter: parent.verticalCenter
        x: mprisRoot.compactMode && lyricsBox.visible ? lyricsBox.width + Appearance.spacing.small : 0
        contentColor: ColorsService.m3Colors.m3OnSecondaryContainer
        containerColor: ColorsService.m3Colors.m3SecondaryContainer
        model: [
            {
                icon: "skip_previous",
                tooltip: qsTr("Previous track")
            },
            {
                icon: PlayersService.active === null ? "question_mark" : PlayersService.active.playbackState === MprisPlaybackState.Playing ? "genres" : "play_circle",
                tooltip: PlayersService.active === null ? qsTr("No active media player") : (PlayersService.active.playbackState === MprisPlaybackState.Playing ? qsTr("Pause") : qsTr("Play"))
            },
            {
                icon: "skip_next",
                tooltip: qsTr("Next track")
            }
        ]
        onButtonClicked: index => {
            if (index === 0)
                PlayersService.active?.previous();
            else if (index === 1)
                PlayersService.active?.togglePlaying();
            else
                PlayersService.active?.next();
        }
    }

    FontMetrics {
        id: artistMetrics

        font: artistText.font
    }

    StyledText {
        id: artistText

        anchors {
            left: rowButton.right
            leftMargin: Appearance.spacing.small
            verticalCenter: rowButton.verticalCenter
        }

        color: ColorsService.m3Colors.m3OnBackground
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        text: PlayersService.active?.trackArtist ?? ""
        visible: text !== ""
        width: visible ? Math.min(Math.ceil(artistMetrics.advanceWidth(text)), mprisRoot.compactMode ? 120 : 160) : 0
        Behavior on width {
            enabled: mprisRoot.compactMode

            NAnim {
                duration: Appearance.animations.durations.normal
            }
        }

        Tooltip {
            anchorItem: artistText
            text: {
                if (!PlayersService.active)
                    return "";
                return [PlayersService.active.trackTitle, PlayersService.active.trackArtist, PlayersService.active.trackAlbum].filter(Boolean).join(" — ");
            }
        }
    }
}
