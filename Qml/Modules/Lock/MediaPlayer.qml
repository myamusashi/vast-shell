pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets

import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Components.Base
import qs.Components.Button
import qs.Services
import qs.Widgets

Item {
    id: root

    readonly property color  dynOnPrimary: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onPrimary ? trackArtColors.onPrimary : Colours.m3Colors.m3OnPrimary
    readonly property color  dynOnSurface: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onSurface ? trackArtColors.onSurface : Colours.m3Colors.m3OnSurface
    readonly property color  dynOnSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.onSurfaceVariant ? trackArtColors.onSurfaceVariant : Colours.m3Colors.m3OnSurfaceVariant
    readonly property color  dynOutline: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.outline ? trackArtColors.outline : Colours.m3Colors.m3Outline
    readonly property color  dynPrimary: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.primary ? trackArtColors.primary : Colours.m3Colors.m3Primary
    readonly property color  dynSurface: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.surface ? trackArtColors.surface : Colours.m3Colors.m3Surface
    readonly property color  dynSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover && trackArtColors.surfaceVariant ? trackArtColors.surfaceVariant : Colours.m3Colors.m3SurfaceVariant
    readonly property bool   hasMultiplePlayers: Players.players.length > 1
    readonly property bool   isPlaying: Players.active?.playbackState === MprisPlaybackState.Playing
    readonly property string playerLabel: Players.active?.identity || qsTr("Media")
    readonly property string trackArtUrl: TrackArt.cachedPath.startsWith("/") ? "file://" + TrackArt.cachedPath : TrackArt.cachedPath

    property bool            expanded: false
    property alias           mediaLayout: mediaColumnLayout
    property var             trackArtColors: TrackArt.colors

    signal                   interactionCompleted

    function                 cyclePlayer() {
        if (Players.players.length <= 1)
            return;
        Players.manualIndex = (Players.index + 1) % Players.players.length;
        interactionCompleted();
    }

    Layout.alignment: Qt.AlignVCenter
    activeFocusOnTab: false
    focus: false
    implicitHeight: mediaCard.implicitHeight
    implicitWidth: 420
    visible: Players.active !== null
    onExpandedChanged: {
        if (expanded)
            Lyrics.syncPlayback();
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
                    text: root.hasMultiplePlayers ? `${root.playerLabel} (${Players.index + 1}/${Players.players.length})` : root.playerLabel
                }

                FloatingButton {
                    color: "transparent"
                    enabled: Players.active?.shuffleSupported ?? false
                    icon.color: Players.active?.shuffle ? root.dynPrimary : root.dynOutline
                    icon.name: Players.active?.shuffle ? "shuffle_on" : "shuffle"
                    size: "small"
                    tooltipText: qsTr("Shuffle")
                    onClicked: {
                        if (Players.active)
                            Players.active.shuffle = !Players.active.shuffle;
                        root.interactionCompleted();
                    }
                }

                FloatingButton {
                    color: "transparent"
                    enabled: Players.active?.loopSupported ?? false
                    icon.color: Players.active?.loopState !== MprisLoopState.None ? root.dynPrimary : root.dynOutline
                    icon.name: Players.active?.loopState === MprisLoopState.Playlist ? "repeat_on" : Players.active?.loopState === MprisLoopState.Track ? "repeat_one_on" : "repeat"
                    size: "small"
                    tooltipText: qsTr("Repeat")
                    onClicked: {
                        if (!Players.active)
                            return;
                        switch (Players.active.loopState) {
                        case MprisLoopState.None:
                            Players.active.loopState = MprisLoopState.Playlist;
                            break;
                        case MprisLoopState.Playlist:
                            Players.active.loopState = MprisLoopState.Track;
                            break;
                        case MprisLoopState.Track:
                            Players.active.loopState = MprisLoopState.None;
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
                visible: Lyrics.lines.length > 0
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: Appearance.margin.small
                Layout.topMargin: Appearance.margin.small
                color: root.dynOnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("No synced lyrics available")
                visible: Lyrics.lines.length === 0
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
                            icon: "music_note"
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
                        text: Players.active?.trackTitle ?? qsTr("Unknown Track")
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.smaller

                        StyledText {
                            Layout.fillWidth: true
                            color: root.dynOnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            text: Players.active?.trackArtist ?? ""
                        }

                        StyledText {
                            color: root.dynOnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: Players.active && Players.active.length > 0 ? `${FormatTimeUtils.formatDuration(Players.boundedPosition(Players.active))} / ${FormatTimeUtils.formatDuration(Players.active.length)}` : ""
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
                            Players.active?.previous();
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
                            Players.active?.togglePlaying();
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
                            Players.active?.next();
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
                value: Players.active === null ? 0 : Players.active.length > 0 ? Players.boundedPosition(Players.active) / Players.active.length : 0
                onMoved: {
                    if (Players.active)
                        Players.active.position = value * Players.active.length;
                    root.interactionCompleted();
                }

                FrameAnimation {
                    running: root.isPlaying
                    onTriggered: Players.active?.positionChanged()
                }
            }
        }
    }
}
