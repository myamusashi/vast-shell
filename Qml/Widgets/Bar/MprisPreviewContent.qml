pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Bar

Item {
    id: root

    readonly property color dynOnPrimary: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onPrimary : Colours.m3Colors.m3OnPrimary
    readonly property color dynOnSurface: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurface : Colours.m3Colors.m3OnSurface
    readonly property color dynOnSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurfaceVariant : Colours.m3Colors.m3OnSurfaceVariant
    readonly property color dynOutline: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.outline : Colours.m3Colors.m3Outline
    readonly property color dynPrimary: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.primary : Colours.m3Colors.m3Primary
    readonly property color dynSurface: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.surface : Colours.m3Colors.m3Surface
    readonly property color dynSurfaceVariant: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.surfaceVariant : Colours.m3Colors.m3SurfaceVariant
    readonly property color dynTertiary: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.tertiary : Colours.m3Colors.m3Tertiary
    readonly property bool  lyricsVisible: BarPanelSizing.mprisLyricsVisible

    property bool           active: false
    property real           bottomCornerRadius: Appearance.rounding.normal
    property real           contentMaxWidth: 420
    property var            trackArtColors: TrackArt.colors

    ClippingRectangle {
        anchors.fill: parent
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: root.bottomCornerRadius
        color: "transparent"
        topLeftRadius: 0
        topRightRadius: 0
        visible: TrackArt.cachedPath !== ""

        Image {
            anchors.fill: parent
            asynchronous: true
            cache: false
            fillMode: Image.PreserveAspectCrop
            source: TrackArt.cachedPath.startsWith("/") ? "file://" + TrackArt.cachedPath : TrackArt.cachedPath
            sourceSize: Qt.size(360, 280)
        }

        Rectangle {
            anchors.fill: parent
            color: GlobalStates.drawerColors
            opacity: 0.7
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {

                GradientStop {
                    color: GlobalStates.drawerColors
                    position: 0.0
                }

                GradientStop {
                    color: "transparent"
                    position: 0.55
                }
            }
        }
    }

    ColumnLayout {
        id: popupLayout

        anchors.horizontalCenter: parent.horizontalCenter
        height: Math.max(0, parent.height - Appearance.margin.normal * 2)
        spacing: Appearance.spacing.small
        width: Math.max(0, Math.min(parent.width - Appearance.margin.normal * 2, root.contentMaxWidth))
        y: Appearance.margin.normal
        Component.onCompleted: Lyrics.syncPlayback()

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            ClippingWrapperRectangle {
                color: "transparent"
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
                        visible: TrackArt.cachedPath === ""
                    }

                    Image {
                        anchors.fill: parent
                        asynchronous: true
                        cache: false
                        fillMode: Image.PreserveAspectCrop
                        source: TrackArt.cachedPath.startsWith("/") ? "file://" + TrackArt.cachedPath : TrackArt.cachedPath
                        sourceSize: Qt.size(96, 96)
                        visible: TrackArt.cachedPath !== ""
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    color: root.dynOnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: Players.active?.trackTitle ?? ""
                }

                StyledText {
                    Layout.fillWidth: true
                    color: root.dynOnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: Players.active?.trackArtist ?? ""
                }
            }
        }

        Wavy {
            Layout.fillWidth: true
            active: root.active
            activeColor: root.dynPrimary
            enableWave: Players.active?.playbackState === MprisPlaybackState.Playing
            implicitHeight: 24
            inactiveColor: root.dynSurfaceVariant
            value: Players.active === null ? 0 : Players.active.length > 0 ? Players.boundedPosition(Players.active) / Players.active.length : 0
            onMoved: Players.active ? Players.active.position = value * Players.active.length : {}

            FrameAnimation {
                running: root.active && Players.active?.playbackState === MprisPlaybackState.Playing
                onTriggered: Players.active.positionChanged()
            }
        }

        LyricsView {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            active: root.active && root.lyricsVisible
            activeColor: Colours.m3Colors.m3OnBackground
            activeFontSize: Appearance.fonts.size.normal
            horizontalAlignment: Text.AlignHCenter
            inactiveColor: Qt.alpha(Colours.m3Colors.m3OnBackground, 0.45)
            inactiveFontSize: Appearance.fonts.size.small
            raised: false
            spacing: 4
            visible: root.lyricsVisible
        }

        RowLayout {
            Layout.alignment: Qt.AlignCenter
            spacing: Appearance.spacing.small

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                enabled: Players.active?.shuffleSupported ?? false
                icon.color: Players.active?.shuffle ? root.dynPrimary : root.dynOutline
                icon.name: Players.active?.shuffle ? "shuffle_on" : "shuffle"
                implicitHeight: 24
                implicitWidth: 24
                onClicked: {
                    if (Players.active)
                        Players.active.shuffle = !Players.active.shuffle;
                }
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.dynOnSurface
                icon.name: "skip_previous"
                icon.size: Appearance.fonts.size.extraLarge
                implicitHeight: 32
                implicitWidth: 32
                onClicked: Players.active?.previous()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.dynOnSurface
                icon.name: Players.active?.playbackState === MprisPlaybackState.Playing ? "pause_circle" : "play_circle"
                icon.size: Appearance.fonts.size.extraLarge
                implicitHeight: 32
                implicitWidth: 32
                onClicked: Players.active?.togglePlaying()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.dynOnSurface
                icon.name: "skip_next"
                icon.size: Appearance.fonts.size.extraLarge
                implicitHeight: 32
                implicitWidth: 32
                onClicked: Players.active?.next()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                enabled: Players.active?.loopSupported ?? false
                icon.color: Players.active?.loopState !== MprisLoopState.None ? root.dynPrimary : root.dynOutline
                icon.name: Players.active?.loopState === MprisLoopState.Playlist ? "repeat_on" : Players.active?.loopState === MprisLoopState.Track ? "repeat_one_on" : "repeat"
                implicitHeight: 24
                implicitWidth: 24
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
                }
            }
        }
    }
}
