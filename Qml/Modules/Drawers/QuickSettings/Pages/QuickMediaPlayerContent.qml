pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import AnotherRipple
import Vast.Lyrics
import Vast.Color

import qs.Core.Configs
import qs.Core.Utils
import qs.Core.States
import qs.Services
import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Services.Theme

Item {
    id: root

    readonly property color accentColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.primary : ColorsService.m3Colors.m3Primary
    readonly property color onSurfaceColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurface : ColorsService.m3Colors.m3OnSurface
    readonly property color onSurfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurfaceVariant : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property color outlineColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.outline : ColorsService.m3Colors.m3Outline
    readonly property color surfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.surfaceVariant : ColorsService.m3Colors.m3SurfaceVariant

    property var            trackArtColors: TrackArtService.colors

    function                playerName(player: MprisPlayer): string {
        return PlayersService.playerName(player);
    }

    ColumnLayout {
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

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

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

            StyledText {
                color: root.onSurfaceColor
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.DemiBold
                text: PlayersService.active == null ? "0:00" : `${FormatTimeUtils.formatDuration(PlayersService.boundedPosition(PlayersService.active))} / ${FormatTimeUtils.formatDuration(PlayersService.active?.length)}`

                Timer {
                    interval: 1000
                    repeat: true
                    running: GlobalStates.isQuickSettingsOpen && PlayersService.active?.playbackState == MprisPlaybackState.Playing
                    onTriggered: PlayersService.active.positionChanged()
                }
            }
        }

        Wavy {
            Layout.fillWidth: true
            active: GlobalStates.isQuickSettingsOpen
            activeColor: root.accentColor
            enableWave: PlayersService.active?.playbackState === MprisPlaybackState.Playing && !pressed
            implicitWidth: 28
            value: PlayersService.active === null ? 0 : PlayersService.active.length > 0 ? PlayersService.boundedPosition(PlayersService.active) / PlayersService.active.length : 0
            onMoved: PlayersService.active ? PlayersService.active.position = value * PlayersService.active.length : {}
        }

        RowLayout {
            Layout.fillWidth: true
            implicitHeight: controlsRow.implicitHeight
            spacing: Appearance.spacing.small

            Item {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
            }

            RowLayout {
                id: controlsRow

                Layout.alignment: Qt.AlignVCenter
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
                    onClicked: {
                        if (PlayersService.active)
                            PlayersService.active.shuffle = !PlayersService.active.shuffle;
                    }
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
                    }
                }
            }

            ComboBox {
                id: playerComboBox

                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.fillWidth: true
                Layout.maximumWidth: Math.max(44, Math.min(130, root.width - controlsRow.implicitWidth - Appearance.spacing.small * 3))
                Layout.preferredWidth: 0

                Tooltip {
                    anchorItem: playerComboBox
                    enabled: !playerComboBox.popup.visible
                    text: qsTr("Switch player (%1)").arg(root.playerName(PlayersService.active))
                }

                currentIndex: PlayersService.index
                model: PlayersService.players
                textRole: "desktopMenu"
                background: null
                indicator: null
                contentItem: RowLayout {
                    spacing: Appearance.spacing.small

                    Item {
                        Layout.fillWidth: true
                    }

                    IconImage {
                        Layout.alignment: Qt.AlignVCenter
                        implicitSize: 20
                        source: IconUtils.iconForPlayer(PlayersService.active)
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: Math.max(0, playerComboBox.width - 20 - Appearance.spacing.small)
                        color: root.onSurfaceColor
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        maximumLineCount: 1
                        text: root.playerName(PlayersService.active)
                        visible: playerComboBox.width >= 60
                    }
                }
                delegate: ItemDelegate {
                    id: playerDelegate

                    required property int         index
                    required property MprisPlayer modelData

                    highlighted: playerComboBox.highlightedIndex === index
                    width: playerComboBox.popup.width
                    background: StyledRect {
                        id: itemBg

                        property bool  colorBlending: false
                        property real  colorBlendProgress: 1.0
                        property color colorFrom
                        property color colorTo
                        property color target: {
                            if (PlayersService.index === playerDelegate.index)
                                return Qt.alpha(root.accentColor, 0.18);
                            if (playerDelegate.highlighted)
                                return Qt.alpha(root.accentColor, 0.08);
                            return "transparent";
                        }

                        anchors {
                            left: parent.left
                            margins: Appearance.margin.small
                            right: parent.right
                        }

                        height: parent.height
                        radius: Appearance.rounding.normal
                        onColorBlendProgressChanged: {
                            if (!colorBlending)
                                return;
                            if (colorBlendProgress >= 1) {
                                color         = colorTo;
                                colorBlending = false;
                            } else if (colorBlendProgress > 0) {
                                color = ColorUtils.blendColors(colorFrom, colorTo, colorBlendProgress);
                            }
                        }
                        onTargetChanged: {
                            colorBlendAnim.stop();
                            colorFrom          = color;
                            colorTo            = target;
                            colorBlending      = true;
                            colorBlendProgress = 0.0;
                            colorBlendAnim.start();
                        }

                        NAnim {
                            id: colorBlendAnim

                            duration: Appearance.animations.durations.small
                            from: 0.0
                            property: "colorBlendProgress"
                            target: itemBg
                            to: 1.0
                        }

                        SimpleRipple {
                            anchors.fill: parent
                            color: root.accentColor
                            xClipRadius: itemBg.radius
                            yClipRadius: itemBg.radius
                            onStop: rePaint()
                        }
                    }
                    contentItem: Row {

                        anchors {
                            left: parent.left
                            leftMargin: Appearance.margin.large
                            right: parent.right
                            rightMargin: Appearance.margin.large
                            verticalCenter: parent.verticalCenter
                        }

                        spacing: Appearance.spacing.normal

                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 20
                            source: IconUtils.iconForPlayer(playerDelegate.modelData)
                        }

                        StyledText {
                            color: root.onSurfaceColor
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: PlayersService.index === playerDelegate.index ? Font.Medium : Font.Normal
                            text: root.playerName(playerDelegate.modelData)
                        }
                    }
                    onClicked: {
                        PlayersService.manualIndex = index;
                        playerComboBox.popup.close();
                    }
                }
                popup: Popup {
                    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                    padding: 0
                    width: 220
                    x: playerComboBox.width - width
                    y: playerComboBox.height + 4
                    background: StyledRect {
                        color: root.surfaceVariantColor
                        radius: Appearance.rounding.large

                        Elevation {
                            anchors.fill: parent
                            level: 2
                            radius: parent.radius - 2
                            z: -1
                        }
                    }
                    contentItem: ListView {
                        id: listView

                        cacheBuffer: 0
                        clip: true
                        currentIndex: PlayersService.index
                        implicitHeight: Math.min(contentHeight, 320)
                        model: playerComboBox.delegateModel
                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                        }
                        footer: Item {
                            height: 8
                        }
                        header: Item {
                            height: 8
                        }
                    }
                    enter: Transition {

                        NAnim {
                            duration: Appearance.animations.durations.small
                            from: 0
                            property: "opacity"
                            to: 1
                        }

                        NAnim {
                            duration: Appearance.animations.durations.small
                            from: 0.95
                            property: "scale"
                            to: 1
                        }
                    }
                    exit: Transition {

                        NAnim {
                            duration: Appearance.animations.durations.small
                            from: 1
                            property: "opacity"
                            to: 0
                        }
                    }
                }
                onActivated: index => PlayersService.manualIndex = index
            }
        }
    }
}
