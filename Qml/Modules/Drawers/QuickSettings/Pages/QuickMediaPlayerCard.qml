pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme
import qs.Widgets.Shared

ColumnLayout {
    id: root

    readonly property color  accentColor: Configs.mediaPlayer.dynamicColorsCover ? TrackArtService.colors.primary : ColorsService.m3Colors.m3Primary
    readonly property string artworkPath: TrackArtService.cachedPath
    readonly property Popup  detailPopup: playerContent.detailPopup
    readonly property bool   lyricsVisible: playerAvailable && Configs.mediaPlayer.showLyrics && LyricsService.lines.length > 0
    readonly property bool   playerAvailable: PlayersService.active !== null

    spacing: Appearance.spacing.normal

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        text: qsTr("No active media player")
        visible: !root.playerAvailable
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: playerContent.implicitHeight
        visible: root.playerAvailable

        ClippingRectangle {
            anchors.fill: parent
            color: "transparent"
            radius: Appearance.rounding.small
            visible: trackArt.status === Image.Ready

            Image {
                id: trackArt

                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                source: root.artworkPath.startsWith("/") ? "file://" + root.artworkPath : root.artworkPath
                sourceSize: Qt.size(560, 200)

                Rectangle {
                    anchors.fill: parent
                    color: ColorsService.m3Colors.m3Background
                    opacity: 0.58
                }
            }
        }

        QuickMediaPlayerContent {
            id: playerContent

            anchors.fill: parent
        }
    }

    LyricsView {
        Layout.fillWidth: true
        Layout.preferredHeight: 160
        active: visible
        activeColor: root.accentColor
        activeFontSize: Appearance.fonts.size.large
        horizontalAlignment: Text.AlignHCenter
        inactiveColor: ColorsService.m3Colors.m3OnSurface
        inactiveFontSize: Appearance.fonts.size.normal
        raised: false
        spacing: Appearance.spacing.small
        visible: root.lyricsVisible
        onVisibleChanged: {
            if (visible)
                LyricsService.syncPlayback();
        }
        Component.onCompleted: {
            if (visible)
                LyricsService.syncPlayback();
        }
    }
}
