pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import AnotherRipple
import Vast.Lyrics
import Vast.Utils

import qs.Core.Configs
import qs.Core.Utils
import qs.Core.States
import qs.Services
import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip

Item {
    id: root

    readonly property color accentColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.primary : Colours.m3Colors.m3Primary
    readonly property color onSurfaceColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurface : Colours.m3Colors.m3OnSurface
    readonly property color onSurfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.onSurfaceVariant : Colours.m3Colors.m3OnSurfaceVariant
    readonly property color outlineColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.outline : Colours.m3Colors.m3Outline
    readonly property color surfaceVariantColor: Configs.mediaPlayer.dynamicColorsCover ? trackArtColors.surfaceVariant : Colours.m3Colors.m3SurfaceVariant

    property var            trackArtColors: TrackArt.colors

    function                cleanDesktopEntry(entry: string): string {
        if (!entry || entry === "No Player")
            return entry;
        const parts = entry.split(".");
        const name  = parts[parts.length - 1];
        return name.charAt(0).toUpperCase() + name.slice(1);
    }

    function                playerName(player: MprisPlayer): string {
        if (!player)
            return "No Player";
        if (player.desktopEntry)
            return DesktopEntries.heuristicLookup(player.desktopEntry)?.name || root.cleanDesktopEntry(player.desktopEntry);
        if (player.identity)
            return player.identity;
        const dbusPrefix = "org.mpris.MediaPlayer2.";
        if (player.dbusName && player.dbusName.startsWith(dbusPrefix)) {
            const service = player.dbusName.slice(dbusPrefix.length).replace(/\.instance\d+$/, "");
            if (service)
                return root.cleanDesktopEntry(service);
        }
        return "Unknown Player";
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
            text: Players.active?.trackTitle ?? ""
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
                text: Players.active?.trackArtist ?? ""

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
                text: Players.active == null ? "0:00" : `${FormatTimeUtils.formatDuration(Players.boundedPosition(Players.active))} / ${FormatTimeUtils.formatDuration(Players.active?.length)}`

                Timer {
                    interval: 1000
                    repeat: true
                    running: GlobalStates.isQuickSettingsOpen && Players.active?.playbackState == MprisPlaybackState.Playing
                    onTriggered: Players.active.positionChanged()
                }
            }
        }

        Wavy {
            Layout.fillWidth: true
            active: GlobalStates.isQuickSettingsOpen
            activeColor: root.accentColor
            enableWave: Players.active?.playbackState === MprisPlaybackState.Playing && !pressed
            implicitWidth: 28
            value: Players.active === null ? 0 : Players.active.length > 0 ? Players.boundedPosition(Players.active) / Players.active.length : 0
            onMoved: Players.active ? Players.active.position = value * Players.active.length : {}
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
                    buttonEnabled: Boolean(Players.active?.shuffleSupported)
                    color: "transparent"
                    disabledTooltipText: qsTr("Shuffle not supported by player")
                    icon.color: Players.active?.shuffleSupported || Players.active?.shuffle ? root.accentColor : root.outlineColor
                    icon.name: Players.active?.shuffleSupported || Players.active?.shuffle ? "shuffle_on" : "shuffle"
                    icon.size: Appearance.fonts.size.larger
                    implicitHeight: 24
                    implicitWidth: 24
                    tooltipText: Players.active?.shuffle ? qsTr("Disable shuffle") : qsTr("Enable shuffle")
                    onClicked: {
                        if (Players.active)
                            Players.active.shuffle = !Players.active.shuffle;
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
                    onClicked: Players.active?.previous()
                }

                FloatingButton {
                    backgroundRadius: Appearance.rounding.normal
                    color: "transparent"
                    icon.color: root.onSurfaceColor
                    icon.name: Players.active?.playbackState === MprisPlaybackState.Playing ? "pause_circle" : "play_circle"
                    icon.size: Math.round(Appearance.fonts.size.extraLarge * 1.2)
                    implicitHeight: 36
                    implicitWidth: 36
                    tooltipText: Players.active?.playbackState === MprisPlaybackState.Playing ? qsTr("Pause") : qsTr("Play")
                    onClicked: Players.active?.togglePlaying()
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
                    onClicked: Players.active?.next()
                }

                FloatingButton {
                    backgroundRadius: Appearance.rounding.normal
                    buttonEnabled: Boolean(Players.active?.loopSupported)
                    color: "transparent"
                    disabledTooltipText: qsTr("Repeat not supported by player")
                    icon.color: Players.active?.loopSupported || (Players.active?.loopState === MprisLoopState.Playlist || Players.active?.loopState === MprisLoopState.Track) ? root.accentColor : root.outlineColor
                    icon.name: Players.active?.loopState === MprisLoopState.Playlist ? "repeat_on" : Players.active?.loopState === MprisLoopState.Track ? "repeat_one_on" : "repeat"
                    implicitHeight: 24
                    implicitWidth: 24
                    tooltipText: Players.active?.loopState === MprisLoopState.Playlist ? qsTr("Repeat: Playlist") : Players.active?.loopState === MprisLoopState.Track ? qsTr("Repeat: Track") : qsTr("Repeat: Off")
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

            ComboBox {
                id: playerComboBox

                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.fillWidth: true
                Layout.maximumWidth: Math.max(44, Math.min(130, root.width - controlsRow.implicitWidth - Appearance.spacing.small * 3))
                Layout.preferredWidth: 0

                Tooltip {
                    anchorItem: playerComboBox
                    enabled: !playerComboBox.popup.visible
                    text: qsTr("Switch player (%1)").arg(root.playerName(Players.active))
                }

                currentIndex: Players.index
                model: Players.players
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
                        source: IconUtils.iconForPlayer(Players.active)
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: Math.max(0, playerComboBox.width - 20 - Appearance.spacing.small)
                        color: root.onSurfaceColor
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        maximumLineCount: 1
                        text: root.playerName(Players.active)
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
                            if (Players.index === playerDelegate.index)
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
                            font.weight: Players.index === playerDelegate.index ? Font.Medium : Font.Normal
                            text: root.playerName(playerDelegate.modelData)
                        }
                    }
                    onClicked: {
                        Players.manualIndex = index;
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
                        currentIndex: Players.index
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
                onActivated: index => Players.manualIndex = index
            }
        }
    }
}
