pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import Vast.Lyrics

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

Item {
    id: root

    readonly property color accentColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.primary : ColorsService.m3Colors.m3Primary
    readonly property Popup detailPopup: null
    readonly property color onSurfaceColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurface : ColorsService.m3Colors.m3OnSurface
    readonly property color onSurfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurfaceVariant : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property color outlineColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.outline : ColorsService.m3Colors.m3Outline
    readonly property color surfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.surfaceVariant : ColorsService.m3Colors.m3SurfaceVariant

    property var            trackArtColors: TrackArtService.colors

    implicitHeight: contentColumn.implicitHeight + Appearance.margin.normal * 2

    ColumnLayout {
        id: contentColumn

        anchors.fill: parent
        anchors.margins: Appearance.margin.normal
        spacing: Appearance.spacing.small

        StyledText {
            id: playerTrackTitle

            Layout.fillWidth: true
            color: root.onSurfaceColor
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: PlayersService.active?.trackTitle ?? ""
            wrapMode: Text.NoWrap

            Tooltip {
                anchorItem: playerTrackTitle
                enabled: playerTrackTitle.truncated
                text: playerTrackTitle.text
            }
        }

        StyledText {
            id: playerArtistText

            Layout.fillWidth: true
            color: Qt.alpha(root.onSurfaceColor, 0.8)
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.DemiBold
            text: PlayersService.active?.trackArtist ?? ""

            Tooltip {
                anchorItem: playerArtistText
                enabled: playerArtistText.truncated
                text: playerArtistText.text
            }
        }

        Wavy {
            Layout.fillWidth: true
            active: root.visible
            activeColor: root.accentColor
            enableWave: PlayersService.active?.playbackState === MprisPlaybackState.Playing && !pressed
            enabled: (PlayersService.active?.canSeek ?? false) && PlayersService.active.lengthSupported
            implicitWidth: 28
            value: PlayersService.active === null ? 0 : PlayersService.active.length > 0 ? PlayersService.boundedPosition(PlayersService.active) / PlayersService.active.length : 0
            onMoved: PlayersService.seekActive(value)
        }

        RowLayout {
            id: controlsRow

            Layout.alignment: Qt.AlignHCenter
            spacing: Appearance.spacing.small

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                buttonEnabled: LyricsProvider.state === LyricsProvider.State.Ready || Configs.mediaPlayer.showLyrics
                color: Configs.mediaPlayer.showLyrics && LyricsProvider.state === LyricsProvider.State.Ready ? Qt.alpha(root.accentColor, 0.16) : "transparent"
                disabledTooltipText: LyricsProvider.state === LyricsProvider.State.Loading ? qsTr("Loading lyrics…") : qsTr("Lyrics unavailable")
                icon.color: LyricsProvider.state === LyricsProvider.State.Ready || Configs.mediaPlayer.showLyrics ? root.accentColor : root.onSurfaceVariantColor
                icon.name: "lyrics"
                icon.size: Appearance.fonts.size.larger
                implicitHeight: 24
                implicitWidth: 24
                tooltipText: Configs.mediaPlayer.showLyrics ? qsTr("Hide lyrics") : qsTr("Show lyrics")
                onClicked: {
                    if (LyricsProvider.state === LyricsProvider.State.Ready || Configs.mediaPlayer.showLyrics)
                        Configs.mediaPlayer.showLyrics = !Configs.mediaPlayer.showLyrics;
                }
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                buttonEnabled: Boolean(PlayersService.active?.shuffleSupported)
                color: "transparent"
                disabledTooltipText: qsTr("Shuffle not supported by player")
                icon.color: PlayersService.active?.shuffleSupported || PlayersService.active?.shuffle ? root.accentColor : root.outlineColor
                icon.name: PlayersService.active?.shuffleSupported || PlayersService.active?.shuffle ? "shuffle_on" : "shuffle"
                icon.size: Appearance.fonts.size.larger
                implicitHeight: 24
                implicitWidth: 24
                tooltipText: PlayersService.active?.shuffle ? qsTr("Disable shuffle") : qsTr("Enable shuffle")
                onClicked: PlayersService.toggleShuffle()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.accentColor
                icon.name: "skip_previous"
                icon.size: Appearance.fonts.size.extraLarge
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Previous track")
                onClicked: PlayersService.active?.previous()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.onSurfaceColor
                icon.name: PlayersService.active?.playbackState === MprisPlaybackState.Playing ? "pause_circle" : "play_circle"
                icon.size: Math.round(Appearance.fonts.size.extraLarge * 1.2)
                implicitHeight: 36
                implicitWidth: 36
                tooltipText: PlayersService.active?.playbackState === MprisPlaybackState.Playing ? qsTr("Pause") : qsTr("Play")
                onClicked: PlayersService.active?.togglePlaying()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.accentColor
                icon.name: "skip_next"
                icon.size: Appearance.fonts.size.extraLarge
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Next track")
                onClicked: PlayersService.active?.next()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                buttonEnabled: Boolean(PlayersService.active?.loopSupported)
                color: "transparent"
                disabledTooltipText: qsTr("Repeat not supported by player")
                icon.color: PlayersService.active?.loopSupported || (PlayersService.active?.loopState === MprisLoopState.Playlist || PlayersService.active?.loopState === MprisLoopState.Track) ? root.accentColor : root.outlineColor
                icon.name: PlayersService.active?.loopState === MprisLoopState.Playlist ? "repeat_on" : PlayersService.active?.loopState === MprisLoopState.Track ? "repeat_one_on" : "repeat"
                implicitHeight: 24
                implicitWidth: 24
                tooltipText: PlayersService.active?.loopState === MprisLoopState.Playlist ? qsTr("Repeat: Playlist") : PlayersService.active?.loopState === MprisLoopState.Track ? qsTr("Repeat: Track") : qsTr("Repeat: Off")
                onClicked: PlayersService.cycleLoopState()
            }
        }

        Item {
            id: playerSwitcherContainer

            Layout.fillWidth: true
            implicitHeight: 34
            visible: PlayersService.players.length > 0

            ListView {
                id: playerCarousel

                readonly property real slotWidth: Math.max(72, Math.floor(width / 3))

                property bool          syncingFromService: false

                function               stepPlayer(delta: int): void {
                    const total = PlayersService.players.length;
                    if (total <= 1)
                        return;
                    const nextIndex = Math.max(0, Math.min(total - 1, PlayersService.index + delta));
                    if (nextIndex !== PlayersService.index)
                        PlayersService.manualIndex = nextIndex;
                }

                function               syncFromService(): void {
                    if (currentIndex === PlayersService.index)
                        return;
                    syncingFromService = true;
                    currentIndex       = PlayersService.index;
                    syncingFromService = false;
                }

                anchors.fill: parent
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                highlightFollowsCurrentItem: true
                highlightMoveDuration: Appearance.animations.durations.expressiveFastSpatial
                highlightRangeMode: ListView.StrictlyEnforceRange
                interactive: count > 1
                model: PlayersService.players
                orientation: ListView.Horizontal
                preferredHighlightBegin: Math.max(0, (width - slotWidth) * 0.5)
                preferredHighlightEnd: preferredHighlightBegin + slotWidth
                snapMode: ListView.SnapToItem
                Component.onCompleted: syncFromService()
                onCountChanged: syncFromService()
                onCurrentIndexChanged: {
                    if (syncingFromService)
                        return;
                    if (currentIndex >= 0 && currentIndex < PlayersService.players.length && currentIndex !== PlayersService.index)
                        PlayersService.manualIndex = currentIndex;
                }
                delegate: Item {
                    id: playerSlot

                    required property int         index
                    required property MprisPlayer modelData

                    readonly property bool        isFocusedPlayer: index === PlayersService.index
                    readonly property string      playerDisplayName: PlayersService.playerName(modelData)

                    height: playerCarousel.height
                    width: playerCarousel.slotWidth

                    Rectangle {
                        id: pillSurface

                        anchors.fill: parent
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        border.color: playerSlot.isFocusedPlayer ? Qt.alpha(root.accentColor, 0.55) : "transparent"
                        border.width: 1
                        color: playerSlot.isFocusedPlayer ? Qt.alpha(root.accentColor, 0.22) : Qt.alpha(root.onSurfaceColor, 0.06)
                        opacity: playerSlot.isFocusedPlayer ? 1.0 : 0.68
                        radius: slotArea.isPressed ? Appearance.rounding.smallToken : (playerSlot.isFocusedPlayer ? Appearance.rounding.full : Appearance.rounding.medium)
                        scale: playerSlot.isFocusedPlayer ? 1.0 : 0.90
                        Behavior on border.color {
                            CAnim {
                                speed: CAnim.Fast
                            }
                        }
                        Behavior on color {
                            CAnim {
                                speed: CAnim.Fast
                            }
                        }
                        Behavior on opacity {
                            EffectsAnim {
                                speed: EffectsAnim.Fast
                            }
                        }
                        Behavior on radius {
                            SpatialAnim {
                                speed: SpatialAnim.Fast
                            }
                        }
                        Behavior on scale {
                            SpatialAnim {
                                speed: SpatialAnim.Fast
                            }
                        }

                        RowLayout {

                            anchors {
                                bottom: parent.bottom
                                left: parent.left
                                leftMargin: Appearance.margin.small
                                right: parent.right
                                rightMargin: Appearance.margin.small
                                top: parent.top
                            }

                            spacing: Appearance.spacing.small * 0.75

                            IconImage {
                                Layout.alignment: Qt.AlignVCenter
                                implicitSize: playerSlot.isFocusedPlayer ? 18 : 15
                                source: IconUtils.iconForPlayer(playerSlot.modelData)
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                color: playerSlot.isFocusedPlayer ? root.onSurfaceColor : root.onSurfaceVariantColor
                                elide: Text.ElideRight
                                font.pixelSize: playerSlot.isFocusedPlayer ? Appearance.fonts.size.medium : Appearance.fonts.size.small
                                font.weight: playerSlot.isFocusedPlayer ? Font.DemiBold : Font.Medium
                                grade: playerSlot.isFocusedPlayer ? 40 : 0
                                maximumLineCount: 1
                                text: playerSlot.playerDisplayName
                                Behavior on color {
                                    CAnim {
                                        speed: CAnim.Fast
                                    }
                                }
                            }
                        }

                        RippleMouseArea {
                            id: slotArea

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            layerColor: playerSlot.isFocusedPlayer ? root.accentColor : root.onSurfaceColor
                            layerRadius: pillSurface.radius
                            rippleColor: root.accentColor
                            onClicked: PlayersService.manualIndex = playerSlot.index
                            onWheel: wheel => wheel.accepted = false
                        }
                    }

                    Tooltip {
                        anchorItem: pillSurface
                        text: playerSlot.isFocusedPlayer ? qsTr("Active player: %1").arg(playerSlot.playerDisplayName) : qsTr("Switch to %1").arg(playerSlot.playerDisplayName)
                    }
                }

                Connections {

                    function onIndexChanged() {
                        playerCarousel.syncFromService();
                    }

                    target: PlayersService
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                enabled: PlayersService.players.length > 1
                onWheel: event => {
                    const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                    if (delta === 0)
                        return;
                    playerCarousel.stepPlayer(delta < 0 ? 1 : -1);
                    event.accepted = true;
                }
            }
        }
    }
}
