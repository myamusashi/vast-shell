pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets

import qs.Core.Configs
import qs.Core.States
import qs.Components.Base
import qs.Components.Button
import qs.Services
import qs.Widgets.Shared
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property color  dynOnPrimary: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onPrimary ? trackArtColors.onPrimary : ColorsService.m3Colors.m3OnPrimary
    readonly property color  dynOnSurface: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onSurface ? trackArtColors.onSurface : ColorsService.m3Colors.m3OnSurface
    readonly property color  dynOnSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onSurfaceVariant ? trackArtColors.onSurfaceVariant : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property color  dynOutline: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.outline ? trackArtColors.outline : ColorsService.m3Colors.m3Outline
    readonly property color  dynPrimary: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.primary ? trackArtColors.primary : ColorsService.m3Colors.m3Primary
    readonly property color  dynSurface: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.surface ? trackArtColors.surface : ColorsService.m3Colors.m3Surface
    readonly property color  dynSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.surfaceVariant ? trackArtColors.surfaceVariant : ColorsService.m3Colors.m3SurfaceVariant
    readonly property bool   hasMultiplePlayers: PlayersService.players.length > 1
    readonly property bool   isPlaying: PlayersService.active?.playbackState === MprisPlaybackState.Playing
    readonly property string playerLabel: PlayersService.active?.identity || qsTr("Media")
    readonly property string trackArtUrl: TrackArtService.cachedPath.startsWith("/") ? "file://" + TrackArtService.cachedPath : TrackArtService.cachedPath

    property bool            expanded: false
    property alias           mediaLayout: mediaColumnLayout
    property var             trackArtColors: TrackArtService.colors

    signal                   interactionCompleted

    function                 cyclePlayer() {
        if (PlayersService.players.length <= 1)
            return;
        PlayersService.manualIndex = (PlayersService.index + 1) % PlayersService.players.length;
        interactionCompleted();
    }

    Layout.alignment: Qt.AlignVCenter
    activeFocusOnTab: false
    focus: false
    implicitHeight: mediaCard.implicitHeight
    implicitWidth: 420
    visible: PlayersService.active !== null
    onExpandedChanged: {
        if (expanded)
            LyricsService.syncPlayback();
    }

    // Expanded Lyrics & Extended Controls drawer anchored directly above mediaCard
    ClippingRectangle {
        id: mediaDrawer

        border.color: Qt.alpha(root.dynOutline, 0.45)
        border.width: 1
        clip: true
        color: root.dynSurface
        implicitHeight: drawerLayout.implicitHeight + Appearance.padding.normal * 2
        implicitWidth: root.width
        opacity: root.expanded ? 1 : 0
        radius: Appearance.rounding.large
        scale: root.expanded ? 1 : 0.94
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.bezierCurve: Appearance.animations.curves.emphasized
            }
        }
        Behavior on scale {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.bezierCurve: Appearance.animations.curves.emphasized
            }
        }

        anchors {
            bottom: mediaCard.top
            bottomMargin: Appearance.spacing.small
            horizontalCenter: parent.horizontalCenter
        }

        Elevation {
            anchors.fill: parent
            level: 3
            radius: parent.radius
        }

        Image {
            anchors.fill: parent
            asynchronous: true
            cache: false
            fillMode: Image.PreserveAspectCrop
            layer.enabled: true
            source: root.trackArtUrl
            sourceSize: Qt.size(420, 220)
            visible: root.trackArtUrl !== ""
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blur: 1.0
                blurEnabled: true
                blurMax: Configs.generals.coverBlurRadius
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.dynSurface
            opacity: 0.84
        }

        ColumnLayout {
            id: drawerLayout

            spacing: Appearance.spacing.small

            anchors {
                left: parent.left
                margins: Appearance.padding.normal
                right: parent.right
                top: parent.top
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    color: root.dynOnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: root.hasMultiplePlayers ? `${root.playerLabel} (${PlayersService.index + 1}/${PlayersService.players.length})` : root.playerLabel
                }

                FloatingButton {
                    color: "transparent"
                    enabled: PlayersService.active?.shuffleSupported ?? false
                    icon.color: PlayersService.active?.shuffle ? root.dynPrimary : root.dynOutline
                    icon.name: PlayersService.active?.shuffle ? "shuffle_on" : "shuffle"
                    size: "small"
                    tooltipText: qsTr("Shuffle")
                    onClicked: {
                        if (PlayersService.active)
                            PlayersService.active.shuffle = !PlayersService.active.shuffle;
                        root.interactionCompleted();
                    }
                }

                FloatingButton {
                    color: "transparent"
                    enabled: PlayersService.active?.loopSupported ?? false
                    icon.color: PlayersService.active?.loopState !== MprisLoopState.None ? root.dynPrimary : root.dynOutline
                    icon.name: PlayersService.active?.loopState === MprisLoopState.Playlist ? "repeat_on" : PlayersService.active?.loopState === MprisLoopState.Track ? "repeat_one_on" : "repeat"
                    size: "small"
                    tooltipText: qsTr("Repeat")
                    onClicked: {
                        if (!PlayersService.active)
                            return;
                        switch (PlayersService.active.loopState) {
                        case MprisLoopState.None:
                            PlayersService.active.loopState = MprisLoopState.Playlist;
                            break;
                        case MprisLoopState.Playlist:
                            PlayersService.active.loopState = MprisLoopState.Track;
                            break;
                        case MprisLoopState.Track:
                            PlayersService.active.loopState = MprisLoopState.None;
                            break;
                        }
                        root.interactionCompleted();
                    }
                }

                FloatingButton {
                    color: "transparent"
                    icon.color: root.dynOnSurface
                    icon.name: "swap_horiz"
                    size: "small"
                    tooltipText: qsTr("Switch player")
                    visible: root.hasMultiplePlayers
                    onClicked: root.cyclePlayer()
                }
            }

            LyricsView {
                Layout.fillWidth: true
                Layout.preferredHeight: 110
                active: root.expanded && mediaDrawer.visible
                activeColor: root.dynOnSurface
                activeFontSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignHCenter
                inactiveColor: Qt.alpha(root.dynOnSurfaceVariant, 0.55)
                inactiveFontSize: Appearance.fonts.size.small
                raised: false
                spacing: 4
                visible: LyricsService.lines.length > 0
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: Appearance.margin.small
                Layout.topMargin: Appearance.margin.small
                color: root.dynOnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("No synced lyrics available")
                visible: LyricsService.lines.length === 0
            }
        }
    }

    // Main Bottom Media Card
    ClippingRectangle {
        id: mediaCard

        anchors.fill: parent
        border.color: Qt.alpha(root.dynOutline, 0.45)
        border.width: 1
        color: GlobalStates.drawerColors
        implicitHeight: mediaColumnLayout.implicitHeight + Appearance.padding.small * 2
        radius: Appearance.rounding.large

        Elevation {
            anchors.fill: parent
            level: 2
            radius: parent.radius
        }

        Image {
            anchors.fill: parent
            asynchronous: true
            cache: false
            fillMode: Image.PreserveAspectCrop
            layer.enabled: true
            source: root.trackArtUrl
            sourceSize: Qt.size(420, 120)
            visible: root.trackArtUrl !== ""
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blur: 0.9
                blurEnabled: true
                blurMax: 28
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.dynSurface
            opacity: 0.8
        }

        ColumnLayout {
            id: mediaColumnLayout

            spacing: 4

            anchors {
                left: parent.left
                margins: Appearance.padding.small
                right: parent.right
                top: parent.top
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                ClippingWrapperRectangle {
                    color: Qt.alpha(root.dynPrimary, 0.2)
                    implicitHeight: 48
                    implicitWidth: 48
                    radius: Appearance.rounding.normal

                    Item {
                        implicitHeight: 48
                        implicitWidth: 48

                        Icon {
                            anchors.centerIn: parent
                            color: root.dynOnSurface
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            themedIcon: IconMap.musicNote
                            visible: coverImage.status !== Image.Ready
                        }

                        Image {
                            id: coverImage

                            anchors.fill: parent
                            asynchronous: true
                            cache: false
                            fillMode: Image.PreserveAspectCrop
                            source: root.trackArtUrl
                            sourceSize: Qt.size(96, 96)
                            visible: status === Image.Ready
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        color: root.dynOnSurface
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: PlayersService.active?.trackTitle ?? qsTr("Unknown Track")
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.smaller

                        StyledText {
                            Layout.fillWidth: true
                            color: root.dynOnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            text: PlayersService.active?.trackArtist ?? ""
                        }

                        StyledText {
                            color: root.dynOnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: PlayersService.active && PlayersService.active.length > 0 ? `${FormatTimeUtils.formatDuration(PlayersService.boundedPosition(PlayersService.active))} / ${FormatTimeUtils.formatDuration(PlayersService.active.length)}` : ""
                            visible: text !== ""
                        }
                    }
                }

                RowLayout {
                    spacing: 4

                    FloatingButton {
                        backgroundRadius: Appearance.rounding.full
                        color: "transparent"
                        icon.color: root.dynOnSurface
                        icon.name: "skip_previous"
                        icon.size: 20
                        size: "small"
                        tooltipText: qsTr("Previous track")
                        onClicked: {
                            PlayersService.active?.previous();
                            root.interactionCompleted();
                        }
                    }

                    FloatingButton {
                        backgroundRadius: Appearance.rounding.full
                        color: root.dynPrimary
                        icon.color: root.dynOnPrimary
                        icon.name: root.isPlaying ? "pause" : "play_arrow"
                        icon.size: 20
                        implicitHeight: 36
                        implicitWidth: 36
                        size: "regular"
                        tooltipText: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                        onClicked: {
                            PlayersService.active?.togglePlaying();
                            root.interactionCompleted();
                        }
                    }

                    FloatingButton {
                        backgroundRadius: Appearance.rounding.full
                        color: "transparent"
                        icon.color: root.dynOnSurface
                        icon.name: "skip_next"
                        icon.size: 20
                        size: "small"
                        tooltipText: qsTr("Next track")
                        onClicked: {
                            PlayersService.active?.next();
                            root.interactionCompleted();
                        }
                    }

                    FloatingButton {
                        backgroundRadius: Appearance.rounding.full
                        color: root.expanded ? Qt.alpha(root.dynPrimary, 0.25) : "transparent"
                        icon.color: root.expanded ? root.dynPrimary : root.dynOnSurfaceVariant
                        icon.name: root.expanded ? "expand_more" : "lyrics"
                        icon.size: 18
                        size: "small"
                        tooltipText: root.expanded ? qsTr("Hide lyrics & controls") : qsTr("Show lyrics & controls")
                        onClicked: {
                            root.expanded = !root.expanded;
                            root.interactionCompleted();
                        }
                    }
                }
            }

            Wavy {
                Layout.fillWidth: true
                activeColor: root.dynPrimary
                enableWave: root.isPlaying
                implicitHeight: 20
                inactiveColor: Qt.alpha(root.dynOnSurfaceVariant, 0.35)
                value: PlayersService.active === null ? 0 : PlayersService.active.length > 0 ? PlayersService.boundedPosition(PlayersService.active) / PlayersService.active.length : 0
                onMoved: {
                    if (PlayersService.active)
                        PlayersService.active.position = value * PlayersService.active.length;
                    root.interactionCompleted();
                }

                FrameAnimation {
                    running: root.isPlaying
                    onTriggered: PlayersService.active?.positionChanged()
                }
            }
        }
    }
}
