pragma ComponentBehavior: Bound

import QtQuick

import qs.Services
import qs.Services.QuickSettings

QuickTileCard {
    id: root

    artwork: VinylArtwork {
        source: mediaState.artworkSource
    }
    statusText: PlayersService.active ? mediaState.playbackTime : qsTr("No active player")
    statusVisible: true
    text: qsTr("Media")
    valueText: PlayersService.active ? mediaState.elapsedTime : "—"

    QuickSettingsMediaState {
        id: mediaState

        active: root.visible
    }
}
